import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/shared/seismic/report_picture/eq_report_pic_bindings.dart';
import 'package:dpip/shared/seismic/report_picture/report_picture.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';

const _fixtureDir = String.fromEnvironment('DPIP_EQR_FFI_FIXTURES');

DynamicLibrary _library(String name) {
  final extension = Platform.isMacOS ? 'dylib' : 'so';
  return DynamicLibrary.open('$_fixtureDir/$name.$extension');
}

Uint8List _render(EqReportPic renderer, List<int> bytes) =>
    renderer.renderSharePngV2(
      Uint8List.fromList(bytes),
      mode: EqMapMode.stations,
      theme: EqTheme.dark,
    );

final class _FailingAllocator implements Allocator {
  _FailingAllocator(this.failAt);

  final int failAt;
  final outstanding = <Pointer<NativeType>>{};
  var allocations = 0;

  @override
  Pointer<T> allocate<T extends NativeType>(int byteCount, {int? alignment}) {
    if (++allocations == failAt) throw StateError('fixture allocation failure');
    final pointer = malloc.allocate<T>(byteCount, alignment: alignment);
    outstanding.add(pointer);
    return pointer;
  }

  @override
  void free(Pointer<NativeType> pointer) {
    expect(outstanding.remove(pointer), isTrue);
    malloc.free(pointer);
  }
}

void main() {
  group(
    'report-picture C ABI test double',
    skip: _fixtureDir.isEmpty
        ? 'Run tool/dev/test_report_picture.sh to build the C fixtures.'
        : null,
    () {
      test('reads the version from a compatible runtime', () {
        final result = ReportPicture.nativeVersion(
          library: Ok(_library('v3-formal-qa')),
        );
        expect(result.valueOrNull, 'test fixture');
      });

      test('reports a missing or incompatible runtime without a version', () {
        final missing = ReportPicture.nativeVersion(
          library: const Err(UnexpectedFailure('Missing fixture')),
        );
        final incompatible = ReportPicture.nativeVersion(
          library: Ok(_library('v3-wrong-major')),
        );
        expect(missing.valueOrNull, isNull);
        expect(incompatible.valueOrNull, isNull);
        expect(
          (missing.failureOrNull as ReportPictureFailure).reason,
          ReportPictureFailureReason.unavailable,
        );
        expect(
          (incompatible.failureOrNull as ReportPictureFailure).reason,
          ReportPictureFailureReason.unsupportedAbi,
        );
      });

      const landscape = EqShareFormat.landscape16By9;
      const information = EqShareFormat.information4By5;
      const story = EqShareFormat.story9By16;
      for (final (variant, qa, formats) in [
        ('v3-modern-production', false, {landscape, information, story}),
        ('v3-modern-qa', true, {landscape, information, story}),
        ('v3-formal-production', false, {landscape, information, story}),
        ('v3-production', false, {landscape, information}),
        ('v3-missing-format', false, {landscape}),
        ('v3-missing-symbol', false, <EqShareFormat>{}),
        ('v3-qa', true, {landscape, information}),
        ('v3-formal-qa', true, {landscape, information, story}),
        ('v3-formal-qa', false, <EqShareFormat>{}),
      ]) {
        test('advertises formal v3 share formats for $variant (qa: $qa)', () {
          final bindings = EqReportPicBindings(_library(variant), storyQa: qa);
          expect(bindings.supportedShareFormats, formats);
          expect(
            () => bindings.supportedShareFormats.clear(),
            throwsUnsupportedError,
          );
        });
      }

      for (final (variant, qa, legacy) in [
        ('v3-modern-production', false, false),
        ('v3-modern-qa', true, false),
        ('v3-formal-production', false, true),
        ('v3-formal-qa', true, true),
      ]) {
        test('$variant gates legacy bytes before the v3 call', () {
          final library = _library(variant);
          final bindings = EqReportPicBindings(library, storyQa: qa);
          expect(bindings.supportsLegacyIntensity, legacy);
          final renderer = EqReportPic.create(bindings, [
            Uint8List.fromList([7]),
          ]);
          addTearDown(renderer.dispose);
          final calls = library
              .lookupFunction<Uint32 Function(), int Function()>(
                'fixture_v3_calls',
              );
          for (final format in EqShareFormat.values) {
            Uint8List render(String id) => renderer.renderSharePngV3(
              File(
                'test/features/earthquake/domain/fixtures/share_input_v3/$id.v3.json',
              ).readAsBytesSync(),
              format: format,
              mode: EqMapMode.stations,
              theme: EqTheme.light,
            );
            final before = calls();
            expect(render('113019-2024-0403-075809'), isNotEmpty);
            if (legacy) {
              expect(render('105006-2016-0206-035726'), isNotEmpty);
            } else {
              expect(
                () => render('105006-2016-0206-035726'),
                throwsA(
                  isA<EqShareRenderException>().having(
                    (error) => error.reason,
                    'reason',
                    EqShareRenderError.unsupportedFeature,
                  ),
                ),
              );
            }
            expect(calls() - before, legacy ? 2 : 1);
          }
        });
      }

      for (final (variant, diagnostic) in [
        ('missing-abi', 'Missing eqr_abi_info'),
        ('old-abi', 'Unsupported native ABI 1.1'),
        ('incompatible-major', 'Unsupported native ABI 2.2'),
        ('missing-v2-capability', 'EQR_CAP_SHARE_INPUT_V2'),
        ('missing-16-9-capability', 'EQR_CAP_PRODUCTION_16_9'),
        ('missing-render', 'Missing eqr_render_share_png_v2'),
      ]) {
        test('rejects $variant when opening the runtime', () {
          final result = probeReportPictureBindings(
            Ok(_library(variant)),
            fromProcess: false,
            legacyV2: true,
          );
          expect(
            result.failureOrNull,
            isA<ReportPictureFailure>()
                .having(
                  (failure) => failure.reason,
                  'reason',
                  ReportPictureFailureReason.unsupportedAbi,
                )
                .having(
                  (failure) => failure.message,
                  'diagnostic',
                  contains(diagnostic),
                ),
          );
        });
      }

      for (final (variant, qa, format, diagnostic) in [
        ('v3-old-minor', false, EqShareFormat.landscape16By9, 'ABI 1.3'),
        ('v3-wrong-major', false, EqShareFormat.landscape16By9, 'ABI 2.4'),
        (
          'v3-missing-capability',
          false,
          EqShareFormat.landscape16By9,
          'EQR_CAP_SHARE_INPUT_V3',
        ),
        (
          'v3-missing-format',
          false,
          EqShareFormat.information4By5,
          'EQR_CAP_PRODUCTION_4_5',
        ),
        (
          'v3-missing-symbol',
          false,
          EqShareFormat.landscape16By9,
          'eqr_render_share_png_v3',
        ),
        ('v3-production', true, EqShareFormat.story9By16, 'profile'),
        ('v3-production', false, EqShareFormat.story9By16, 'bit 10'),
        ('v3-qa', false, EqShareFormat.landscape16By9, 'profile'),
        (
          'v3-missing-qa-symbol',
          true,
          EqShareFormat.story9By16,
          'eqr_qa_render_story_png_v2',
        ),
        (
          'v3-formal-missing-symbol',
          false,
          EqShareFormat.story9By16,
          'eqr_render_share_png_v3',
        ),
        ('v3-formal-qa', false, EqShareFormat.story9By16, 'profile'),
        ('v3-formal-production', true, EqShareFormat.story9By16, 'profile'),
      ]) {
        test('v3 rejects $variant for ${format.name} (qa: $qa)', () {
          final renderer = EqReportPic.create(
            EqReportPicBindings(_library(variant), storyQa: qa),
            [
              Uint8List.fromList([7]),
            ],
          );
          addTearDown(renderer.dispose);
          expect(
            () => renderer.renderSharePngV3(
              Uint8List.fromList([4]),
              format: format,
              mode: EqMapMode.towns,
              theme: EqTheme.dark,
            ),
            throwsA(
              isA<EqShareRenderException>()
                  .having(
                    (error) => error.reason,
                    'reason',
                    EqShareRenderError.unsupportedFeature,
                  )
                  .having((error) => error.nativeStatus, 'status', isNull)
                  .having(
                    (error) => error.message,
                    'diagnostic',
                    contains(diagnostic),
                  ),
            ),
          );
        });
      }

      for (final (variant, qa, format) in [
        ('v3-production', false, EqShareFormat.landscape16By9),
        ('v3-production', false, EqShareFormat.information4By5),
        ('v3-qa', true, EqShareFormat.story9By16),
        ('v3-missing-qa-symbol', true, EqShareFormat.landscape16By9),
        ('v3-missing-qa-symbol', true, EqShareFormat.information4By5),
        ('v3-formal-missing-qa-symbol', true, EqShareFormat.story9By16),
        ('v3-formal-without-qa-symbols', true, EqShareFormat.story9By16),
        for (final format in EqShareFormat.values) ...[
          ('v3-formal-production', false, format),
          ('v3-formal-qa', true, format),
        ],
      ]) {
        test(
          '$variant ${format.name} uses its versioned options ABI without fallback',
          () {
            final library = _library(variant);
            final renderer = EqReportPic.create(
              EqReportPicBindings(library, storyQa: qa),
              [
                Uint8List.fromList([7]),
              ],
            );
            final live = library
                .lookupFunction<Uint32 Function(), int Function()>(
                  'fixture_live_renderers',
                );
            final outstanding = library
                .lookupFunction<Uint32 Function(), int Function()>(
                  'fixture_outstanding_buffers',
                );
            Uint8List render(int byte) => renderer.renderSharePngV3(
              Uint8List.fromList([byte]),
              format: format,
              mode: EqMapMode.towns,
              theme: EqTheme.dark,
            );
            final v3Calls = library
                .lookupFunction<Uint32 Function(), int Function()>(
                  'fixture_v3_calls',
                );
            final qaCalls = library
                .lookupFunction<Uint32 Function(), int Function()>(
                  'fixture_qa_v3_calls',
                );
            final beforeV3 = v3Calls();
            final beforeQa = qaCalls();
            final png = render(4);
            final legacyQa = variant == 'v3-qa';
            expect(v3Calls() - beforeV3, legacyQa ? 0 : 1);
            expect(qaCalls() - beforeQa, legacyQa ? 1 : 0);
            expect(outstanding(), 0);
            expect(
              () => render(2),
              throwsA(
                isA<EqShareRenderException>()
                    .having(
                      (error) => error.reason,
                      'reason',
                      EqShareRenderError.unsupportedVersion,
                    )
                    .having((error) => error.nativeStatus, 'status', -2)
                    .having(
                      (error) => error.message,
                      'diagnostic',
                      'fixture render error',
                    ),
              ),
            );
            renderer.dispose();
            expect(live(), 0);
            expect(png, [4, 2, 1]);
          },
        );
      }

      for (final (variant, qa) in [
        ('v3-formal-production', false),
        ('v3-formal-qa', true),
      ]) {
        test('$variant classifies coverage errors without fallback', () {
          final bindings = EqReportPicBindings(_library(variant), storyQa: qa);
          expect(bindings.supportsProductionStory9By16, isTrue);
          final renderer = EqReportPic.create(bindings, [
            Uint8List.fromList([7]),
          ]);
          addTearDown(renderer.dispose);

          Uint8List render(int byte, EqShareFormat format) =>
              renderer.renderSharePngV3(
                Uint8List.fromList([byte]),
                format: format,
                mode: EqMapMode.towns,
                theme: EqTheme.dark,
              );

          for (final format in [
            EqShareFormat.landscape16By9,
            EqShareFormat.story9By16,
          ]) {
            for (final (byte, reason, status) in [
              (
                253,
                EqShareRenderError.basemapCoverageOutsideVerifiedRegion,
                -3,
              ),
              (252, EqShareRenderError.unsupportedFeature, -3),
              (251, EqShareRenderError.unsupportedVersion, -2),
            ]) {
              expect(
                () => render(byte, format),
                throwsA(
                  isA<EqShareRenderException>()
                      .having((e) => e.reason, 'reason', reason)
                      .having((e) => e.nativeStatus, 'status', status),
                ),
              );
            }
          }

          expect(render(253, EqShareFormat.information4By5), [253, 2, 1]);
          expect(render(4, EqShareFormat.story9By16), [4, 2, 1]);
        });
      }

      test('Story QA uses format 3 and frees the native PNG', () {
        final library = _library('story-qa');
        final bindings = EqReportPicBindings(library);
        final renderer = EqReportPic.create(bindings, [
          Uint8List.fromList([7]),
        ]);
        addTearDown(renderer.dispose);
        expect(bindings.supportsStoryQa, isTrue);
        expect(
          renderer.renderSharePngV2(
            Uint8List.fromList([4]),
            format: EqShareFormat.story9By16,
            mode: EqMapMode.towns,
            theme: EqTheme.dark,
          ),
          [4, 2, 1],
        );
        final live = library.lookupFunction<Uint32 Function(), int Function()>(
          'fixture_outstanding_buffers',
        );
        expect(live(), 0);
        expect(
          EqReportPicBindings(_library('abi-1-3')).supportsStoryQa,
          isFalse,
        );
      });

      for (final variant in [
        'supported',
        'missing-4-5-symbol',
        'missing-4-5-capability',
        'abi-1-3',
      ]) {
        test('negotiates 4:5 support with $variant', () {
          final lib = _library(variant);
          final bindings = EqReportPicBindings(lib);
          final invalidFrees = lib
              .lookupFunction<Uint32 Function(), int Function()>(
                'fixture_invalid_buffer_frees',
              );
          final owner = EqReportPic.create(bindings, [
            Uint8List.fromList([7]),
          ]);
          addTearDown(owner.dispose);
          expect(_render(owner, [3]), [3, 1, 1]);
          Uint8List portrait() => owner.renderSharePngV2(
            Uint8List.fromList([4]),
            mode: EqMapMode.towns,
            theme: EqTheme.light,
            format: EqShareFormat.information4By5,
          );
          final supported = variant == 'abi-1-3';
          expect(bindings.supportsInformation4By5, supported);
          if (supported) {
            expect(portrait(), [4, 2, 0]);
          } else {
            expect(
              portrait,
              throwsA(
                isA<EqShareRenderException>()
                    .having(
                      (e) => e.reason,
                      'reason',
                      EqShareRenderError.unsupportedFeature,
                    )
                    .having((e) => e.nativeStatus, 'native status', isNull),
              ),
            );
          }
          expect(_render(owner, [5]), [5, 1, 1]);
          expect(invalidFrees(), 0);
        });
      }

      test('frees temporary fonts after partial initialization fails', () {
        final bindings = EqReportPicBindings(_library('supported'));
        final fonts = [
          Uint8List.fromList([7]),
          Uint8List.fromList([8]),
        ];
        for (final failAt in [2, 4]) {
          final allocator = _FailingAllocator(failAt);
          addTearDown(() {
            for (final pointer in allocator.outstanding) {
              malloc.free(pointer);
            }
          });
          expect(
            () => EqReportPic.create(bindings, fonts, fontAllocator: allocator),
            throwsStateError,
          );
          expect(allocator.allocations, failAt);
          expect(allocator.outstanding, isEmpty);
        }
      });

      test('copies output, frees once, and releases failed copies and owned handles', () {
        final lib = _library('supported');
        final bindings = probeReportPictureBindings(
          Ok(lib),
          fromProcess: false,
          legacyV2: true,
        ).valueOrNull!;
        final frees = lib.lookupFunction<Uint32 Function(), int Function()>(
          'fixture_buffer_frees',
        );
        final live = lib.lookupFunction<Uint32 Function(), int Function()>(
          'fixture_live_renderers',
        );
        final outstanding = lib
            .lookupFunction<Uint32 Function(), int Function()>(
              'fixture_outstanding_buffers',
            );
        // Every free the Dart side makes must match a live buffer: a second
        // free or a wrong length is counted here instead of being ignored.
        final invalid = lib.lookupFunction<Uint32 Function(), int Function()>(
          'fixture_invalid_buffer_frees',
        );
        final startFrees = frees();
        List<int>? firstPng;
        for (var i = 0; i < 2; i++) {
          final owner = EqReportPic.create(bindings, [
            Uint8List.fromList([7]),
          ]);
          try {
            expect(live(), 1);
            final borrowed = EqReportPic.fromAddress(bindings, owner.address);
            final png = _render(borrowed, [2 + i]);
            borrowed.dispose();
            expect(live(), 1);
            expect(png, [2 + i, 1, 1]);
            firstPng ??= png;
            expect(frees(), startFrees + 1 + 3 * i);

            expect(() => _render(owner, [1]), throwsA(isA<ArgumentError>()));
            expect(frees(), startFrees + 2 + 3 * i);
            expect(
              () => _render(owner, [255]),
              throwsA(
                isA<EqReportPicException>().having(
                  (error) => error.message,
                  'diagnostic',
                  contains('empty PNG buffer'),
                ),
              ),
            );
            expect(
              () => _render(owner, [0]),
              throwsA(
                isA<EqReportPicException>().having(
                  (error) => error.message,
                  'diagnostic',
                  contains('without a PNG buffer'),
                ),
              ),
            );
            expect(
              () => _render(owner, []),
              throwsA(
                isA<EqShareRenderException>()
                    .having(
                      (error) => error.reason,
                      'reason',
                      EqShareRenderError.invalidArgument,
                    )
                    .having((error) => error.nativeStatus, 'status', -1)
                    .having(
                      (error) => error.message,
                      'diagnostic',
                      'fixture render error',
                    ),
              ),
            );
            expect(frees(), startFrees + 3 + 3 * i);
          } finally {
            owner.dispose();
          }
          owner.dispose();
          expect(live(), 0);
          expect(firstPng, [2, 1, 1]);
          expect(outstanding(), 0);
          expect(invalid(), 0);
        }
      });
    },
  );
}
