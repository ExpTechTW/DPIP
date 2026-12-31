import com.android.build.api.instrumentation.AsmClassVisitorFactory
import com.android.build.api.instrumentation.ClassContext
import com.android.build.api.instrumentation.ClassData
import com.android.build.api.instrumentation.FramesComputationMode
import com.android.build.api.instrumentation.InstrumentationParameters
import com.android.build.api.instrumentation.InstrumentationScope
import java.io.FileInputStream
import java.util.Properties
import org.objectweb.asm.ClassVisitor
import org.objectweb.asm.Label
import org.objectweb.asm.MethodVisitor
import org.objectweb.asm.Opcodes

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Firebase (processes google-services.json).
    id("com.google.gms.google-services")
}

// Release signing is read from android/key.properties (kept out of version control;
// supplied locally or by CI). Falls back to debug signing when absent.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

/// The version the stores see, kept deliberately apart from the one people
/// read.
///
/// `versionCode` is the *only* thing Play orders by, so it must increase and
/// nothing else about it matters. `versionName` is free text and is the label
/// a human was given — `26w33a`, `26.1`. Deriving one from the other, as this
/// file used to (`major×10⁸ + minor×10⁶ + …`), welds them together: the label
/// can then never be restyled, reordered or renamed without the ordinal
/// moving with it, and a label that is not three integers cannot exist at all.
///
/// Both now come from `tool/release/version.sh` by way of CI, which is the one place
/// that decides. Locally, where neither is set, the build falls back to
/// Flutter's own numbers so `flutter run` keeps working.
/// Play's ordinal, straight from Flutter's `--build-number`.
///
/// One source, not two. It used to also read a `DPIP_CODE` environment
/// variable, which meant two ways to set the same field and no rule about
/// which won — and the two carry different numbers now that each store has its
/// own floor (`tool/release/version.sh`). Play's is deliberately the small one: it has
/// published nothing, and a code that turns out to be too low fails the
/// *upload*, before anything is served, which costs one line to fix.
val dpipVersionCode: Int = flutter.versionCode

val dpipVersionName: String =
    System.getenv("DPIP_LABEL")?.takeIf { it.isNotBlank() } ?: flutter.versionName

android {
    namespace = "com.exptech.dpip"
    // Ahead of Flutter's default (36): the Android 17 Live Update layout uses
    // Notification.MetricStyle, which only exists from API 37. Nothing else
    // moves with it — targetSdk stays Flutter's, and every API-37 call sits
    // behind a Build.VERSION check, so older devices run what they always did.
    // CI installs the platform first: tool/internal/android_platform.sh reads
    // this line, so keep it a plain number.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    flavorDimensions += "reportRenderer"
    productFlavors {
        create("production") {
            dimension = "reportRenderer"
            manifestPlaceholders["instagramStoriesEnabled"] = "true"
        }
        create("storyqa") {
            dimension = "reportRenderer"
            applicationIdSuffix = ".storyqa"
        }
    }

    val rendererRoot = rootProject.file("../native/eq_report_pic")
    sourceSets.getByName("production").jniLibs.srcDir(rendererRoot.resolve("production/android"))
    // The year-review picture renderer, built by tool/dev/build_review_picture.sh.
    sourceSets.getByName("main").jniLibs.srcDir(rootProject.file("../native/dpip_review_pic/android"))

    // Only the debug QA flavor can consume a locally verified QA stage.
    providers.environmentVariable("DPIP_EQR_QA_STAGE").orNull?.let { path ->
        val stage = file(path)
        require(stage.name == "qa") { "Expected a verified QA report renderer stage: $stage" }
        val jni = stage.resolve("android")
        val expected = setOf("arm64-v8a/libeq_report_pic_story_qa.so", "x86_64/libeq_report_pic_story_qa.so")
        check(jni.walkTopDown().filter { it.isFile }.map { it.relativeTo(jni).invariantSeparatorsPath }.toSet() == expected) {
            "Missing or unexpected QA report renderer libraries in $jni"
        }
        sourceSets.getByName("storyqa").jniLibs.srcDir(jni)
    }
    // Vendored stripped. Stripping them again would change the bytes their hashes are checked against.
    packaging.jniLibs.keepDebugSymbols +=
        setOf("**/libeq_report_pic.so", "**/libeq_report_pic_story_qa.so", "**/libdpip_review_pic.so")

    // Robolectric inflates the Widget's real layouts and resolves its real
    // resources, so the unit-test run needs the merged resource table — which
    // is off by default for Android unit tests.
    testOptions {
        unitTests {
            isIncludeAndroidResources = true
        }
    }

    compileOptions {
        // Required by awesome_notifications (uses desugared java.time/etc.).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.exptech.dpip"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        manifestPlaceholders["instagramStoriesEnabled"] = "false"
        versionCode = dpipVersionCode
        versionName = dpipVersionName

        // The Widget's on-device suite (`src/androidTest`), which a JVM runner
        // cannot stand in for: the real `RemoteViews` inflater, the real SQLite,
        // and the real provider metadata the launcher reads. It runs from
        // android.yml on an emulator, which is the only place a device exists.
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"

        // Flutter ≥3.35 auto-sets release abiFilters to its 3 supported
        // architectures (union with whatever defaultConfig declares).
        // Keep only ARM64 devices and x86_64 emulators.
        // armeabi-v7a and x86 are intentionally unsupported.
        // This also drops unused libmaplibre.so copies (~18MB uncompressed).
        ndk {
            abiFilters.clear()
            abiFilters.addAll(listOf("arm64-v8a", "x86_64"))
        }
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    // Android lint, as a gate rather than a report.
    //
    // `lintDebug` runs from `tool/dev/lint_android.sh` and from android.yml. The
    // baseline it points at records the issues that were already there before
    // the Widget existed — a `NewApi` call in `LocationFetcher`, which belongs
    // to the location reporter rather than to this change — so the gate is about
    // anything *new*. Without it the task fails on day one on somebody else's
    // code, which is how a lint gate gets deleted instead of fixed.
    lint {
        baseline = file("lint-baseline.xml")
    }

    buildTypes {
        release {
            signingConfig =
                if (keystorePropertiesFile.exists()) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
        }
    }
}

val verifyProductionReportRenderer = tasks.register<Exec>("verifyProductionReportRenderer") {
    val python = if (System.getProperty("os.name").startsWith("Windows")) "python" else "python3"
    commandLine(python, rootProject.file("../tool/internal/verify_report_picture_package.py"), "vendored")
}
tasks.matching { it.name.startsWith("preProduction") && it.name.endsWith("Build") }.configureEach {
    dependsOn(verifyProductionReportRenderer)
}

androidComponents {
    beforeVariants(selector().withFlavor("reportRenderer" to "storyqa")) { variant ->
        variant.enable = variant.buildType == "debug"
    }
    // See AwesomeAlarmFlagsPatch below. The unit tests get the same classes as
    // the APK, so AwesomeAlarmFlagsPatchTest checks the patch the app ships.
    onVariants { variant ->
        val components = listOf(variant) + variant.hostTests.values
        for (instrumentation in components.map { it.instrumentation }) {
            instrumentation.transformClassesWith(
                AwesomeAlarmFlagsPatch::class.java,
                InstrumentationScope.ALL,
            ) {}
            // The patch adds a branch, so the patched method needs new stack
            // map frames; every other class is copied as it is.
            instrumentation.setAsmFramesComputationMode(
                FramesComputationMode.COMPUTE_FRAMES_FOR_INSTRUMENTED_METHODS,
            )
        }
    }
}

// The patch below was read off awesome_notifications 0.12.1's AndroidAwnCore
// (0.12.1) and holds for exactly that. Any other version stops the build here
// rather than shipping a patch nobody checked against it — see the class.
run {
    val verified = "0.12.1"
    // Git can check out the lockfile with CRLF on Windows; match normalized LF.
    val lock = rootProject.file("../pubspec.lock").readText().replace("\r\n", "\n")
    val resolved = Regex("""\n  awesome_notifications:\n(?:    .*\n)*?    version: "([^"]+)"""")
        .find(lock)?.groupValues?.get(1)
    check(resolved == verified) {
        "awesome_notifications is $resolved, but AwesomeAlarmFlagsPatch (android/app/build.gradle.kts) " +
            "was verified against $verified. Re-read NotificationBuilder.setCategoryFlags in the new " +
            "AndroidAwnCore with javap, adjust the patch, run AwesomeAlarmFlagsPatchTest, then update `verified`."
    }
}

// QA uses the explicit Dart Firebase options and has its own application ID.
tasks.matching { it.name == "processStoryqaDebugGoogleServices" }.configureEach {
    enabled = false
}
tasks.matching { it.name == "mergeStoryqaDebugNativeLibs" }.configureEach {
    doFirst {
        check(providers.environmentVariable("DPIP_EQR_QA_STAGE").orNull?.let { file(it).name } == "qa") {
            "Story QA requires a verified QA native stage. Use tool/dev/run_report_sharing.sh."
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}


// Robolectric reads the app's *merged assets* — the generated township
// resources are app assets, and the unit-test packaging task therefore consumes
// the directory the Flutter Gradle plugin writes into. AGP declares that edge
// for the app tasks but not for the unit-test packaging tasks, so Gradle's
// task-order validation fails the build with "uses this output ... without
// declaring an explicit or implicit dependency". Declaring it is the fix Gradle
// itself proposes; the alternative is dropping `isIncludeAndroidResources`,
// which is what makes `RemoteViews.apply` and the SQLite/resources tests
// possible at all.
tasks.matching { it.name == "packageProductionDebugUnitTestForUnitTest" }.configureEach {
    dependsOn("copyFlutterAssetsProductionDebug")
}
tasks.matching { it.name == "packageProductionReleaseUnitTestForUnitTest" }.configureEach {
    dependsOn("copyFlutterAssetsProductionRelease")
}

// The JVM suite in parallel forks. Gradle runs a test task in a single JVM by
// default, which left ~630 Robolectric tests on one fork for 15-30 minutes. A
// fork keeps about two cores busy, hence half the processors. Gradle hands out
// whole classes, so the slowest class (a render-regression matrix, ~5 minutes)
// is the floor. No state crosses a fork: each class writes its evidence to a
// build/ directory of its own, Robolectric gives every test a fresh app data
// directory, and its runtime download is file-locked across processes.
tasks.withType<Test>().configureEach {
    maxParallelForks = (Runtime.getRuntime().availableProcessors() / 2).coerceAtLeast(1)
}

// The JVM suite as three CI jobs, `tool/dev/test_android.sh -Pdpip.testShard=<k>/3`
// each (android.yml). Without the property nothing below applies.
//
// More forks cannot make it shorter on their own. Gradle hands a fork whole
// classes, and the three render-regression matrices below are 86% of the
// suite's time; the largest is 641 of its 2146 test-seconds, and as one class
// it is the floor however many forks or jobs there are. Each runs its
// matrix on API 26 and on API 35, and Robolectric names every variant but the
// last `<method>[<sdk>]`, so each is cut once more: its `[26]` half, and the
// rest. A class's halves have to be on different shards, or one fork runs both.
//
// Each matrix names the shard that runs its `[26]` half and the shard that runs
// the rest; the last shard runs every test the others do not. Shard 1 runs
// Compact's and Roomy's `[26]` halves, one per fork; shard 2 Tight's `[26]`
// half beside the rest of Compact; shard 3 the rest of Tight and Roomy with
// everything else. Measured on a 16-core Mac on 2026-11-30 and scheduled onto
// two forks, as on a runner, that is 179, 245 and 336 s of tests, against
// 1073 s for the whole suite (the runner's own run took 1056). Three jobs
// rather than four, because the organisation's 20 concurrent jobs are shared
// by every workflow.
//
// Nothing can fall between the shards. A `[26]` half is included on its own
// shard and excluded from the last. The rest of a matrix is included, minus
// `[26]`, on its own shard, and the whole class excluded from the last; or,
// when the last is its shard, simply left there. Every other test is in the
// last shard alone, because each other shard includes only what is listed
// here. A name here that no longer exists fails the build rather than quietly
// unbalancing the shards; a new heavy class lands in the last shard, which
// makes it slower but leaves it complete.
val testShardCount = 3
val testShardMatrices = mapOf(
    // class to (shard of its `[26]` half, shard of the rest)
    "com.exptech.dpip.widget.WidgetCompactAccessibilityTest" to (1 to 2),
    "com.exptech.dpip.widget.WidgetLargeTightForecastRegressionTest" to (2 to 3),
    "com.exptech.dpip.widget.WidgetLargeRoomyForecastRegressionTest" to (1 to 3),
)
providers.gradleProperty("dpip.testShard").orNull?.let { spec ->
    val shard = spec.removeSuffix("/$testShardCount").toIntOrNull()
    require(shard != null && shard in 1..testShardCount) {
        "dpip.testShard=$spec: expected <k>/$testShardCount, as android/app/build.gradle.kts defines"
    }
    for ((name, halves) in testShardMatrices) {
        val (api26, rest) = halves
        require(api26 in 1 until testShardCount && rest in 1..testShardCount && api26 != rest) {
            "testShardMatrices: $name's `[26]` half needs a shard before the last, and its rest another"
        }
        require(file("src/test/kotlin/${name.replace('.', '/')}.kt").isFile) {
            "testShardMatrices names $name, which is not in src/test/kotlin: renamed or deleted?"
        }
    }
    // A shard before the last with nothing listed would include nothing and so
    // run everything.
    for (k in 1 until testShardCount) {
        require(testShardMatrices.values.any { (api26, rest) -> api26 == k || rest == k }) {
            "testShardMatrices assigns nothing to shard $k/$testShardCount"
        }
    }
    tasks.withType<Test>().configureEach {
        for ((name, halves) in testShardMatrices) {
            val (api26, rest) = halves
            when {
                shard == testShardCount -> {
                    filter.excludeTestsMatching("$name.*[26]")
                    if (rest != testShardCount) filter.excludeTestsMatching(name)
                }
                shard == api26 -> filter.includeTestsMatching("$name.*[26]")
                shard == rest -> {
                    filter.includeTestsMatching(name)
                    filter.excludeTestsMatching("$name.*[26]")
                }
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Official Play in-app updates API (developer.android.com/guide/playcore/in-app-updates/kotlin-java).
    implementation("com.google.android.play:app-update:2.1.0")
    // Only the native widget picker uses MDC; Flutter and RemoteViews keep their themes.
    implementation("com.google.android.material:material:1.14.0")
    // Lets MapCacheChannel use MapLibre APIs directly:
    // the maplibre_gl plugin's SDK isn't on the app's compile classpath.
    // maplibre_gl ≥0.26 switched to the OpenGL artifact and excludes the
    // unsuffixed `android-sdk` — keep this in sync or mergeReleaseNativeLibs
    // dies on duplicate `lib/arm64-v8a/libmaplibre.so`.
    implementation("org.maplibre.gl:android-sdk-opengl:13.3.0")
    // Lets the native background-location layer use the Fused Location Provider
    // and Geofencing API directly. Already in the APK transitively via
    // geolocator / maplibre_gl; this promotes it to the app's compile
    // classpath. Keep ≥ maplibre_gl's pin (21.3.0).
    implementation("com.google.android.gms:play-services-location:21.3.0")
    // Custom Tabs, for the ExpTech sign-in page (WebAuthChannel). Already in
    // the APK through url_launcher_android; keep it at that plugin's version.
    implementation("androidx.browser:browser:1.9.0")
    // PackageManagerCompat.getUnusedAppRestrictionsStatus / IntentCompat's
    // manage-unused-app-restrictions intent, for UnusedAppRestrictionsChannel.
    // Already in the APK transitively through the Flutter embedding, but a
    // transitive version is not a contract — pin it explicitly rather than
    // compile against whatever the dependency graph happens to resolve.
    implementation("androidx.core:core-ktx:1.13.1")
    // getUnusedAppRestrictionsStatus returns a ListenableFuture, which lives in
    // guava's listenablefuture artifact — androidx.core declares it but does not
    // put it on a consumer's compile classpath, so calling addListener/get needs
    // this explicitly.
    implementation("androidx.concurrent:concurrent-futures:1.2.0")
    // Durable, queryable watchdog behind the geofence/alarm background-location
    // path. WorkManager persists its unique periodic work across process death
    // and reboot; it only repairs an overdue path and never takes a healthy
    // path's extra location fix.
    implementation("androidx.work:work-runtime:2.11.2")
    // Backports java.time/etc. for awesome_notifications (see compileOptions).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // DpipFcmService extends awesome_notifications_fcm's DartFcmService. The
    // plugin puts that class on this module's compile classpath but not its
    // supertypes — AwesomeFcmService and firebase-messaging's
    // FirebaseMessagingService — which it depends on as `implementation`.
    // Compile-only: the APK already carries both through the plugin, at the
    // versions it resolves. Keep these at the plugin's own (its
    // android/build.gradle, and FirebaseSDKVersion in firebase_core's
    // gradle.properties for the BoM that picks firebase-messaging) when
    // pubspec moves either; DpipFcmServiceTest checks the hook at runtime.
    compileOnly("me.carda:AndroidAwnFcmCore:0.12.0")
    compileOnly("com.google.firebase:firebase-messaging:25.1.0")

    // The Widget's native unit tests.
    //
    // JUnit alone covers the pure policy (JSON, contracts, ordering,
    // presentation, solar time, the time protocols). The wiring that only exists
    // at runtime — `RemoteViews.apply` against the real layouts, the SQLite
    // store's SQL, WorkManager's scheduling, the configuration Activity and the
    // provider's restore path — needs an Android runtime, and there is no device
    // or emulator here or on the CI runner. Robolectric supplies one on the JVM,
    // so those tests run everywhere `tool/dev/test_android.sh` runs.
    //
    // `work-testing` provides the WorkManager test initializer, which is the
    // only way to inspect what was enqueued without a real scheduler.
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.16")
    testImplementation("androidx.test:core:1.6.1")
    testImplementation("androidx.work:work-testing:2.11.2")

    androidTestImplementation("androidx.test.ext:junit:1.2.1")
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test:rules:1.6.1")
}

/**
 * Stops awesome_notifications from making an alarm-category notification
 * insistent and uncleable — and only that.
 *
 * **Why the category at all.** Android 16+ devices with the
 * `android.app.restrict_audio_attributes_alarm` flag (a Pixel 9 on Android 17,
 * for one) let a notification play on its channel's `USAGE_ALARM` only when
 * its category is `Notification.CATEGORY_ALARM`; every other one is quietly
 * moved to `USAGE_NOTIFICATION` (`NotificationChannelExtractor.process` in
 * AOSP). So every DPIP alert on an alarm-volume channel has to carry that
 * category, or it plays on the notification volume.
 *
 * **Why the patch.** awesome's only way to set it is its own
 * `NotificationCategory.Alarm`, and `NotificationBuilder.setCategoryFlags`
 * (AndroidAwnCore 0.12.1) answers that with `FLAG_INSISTENT | FLAG_NO_CLEAR`:
 * the sound repeats until the notification is opened, and "clear all" will
 * not remove it — the "alert loops forever" report that made the app stop
 * setting the category at all (`lib/core/notifications/notification_service.dart`,
 * `contentFromData`). This returns from that method before it touches the
 * flags when the category is `Alarm`; `Call` and every other category go
 * through it unchanged.
 *
 * **What it depends on, and what stops a silent no-op.** The method's name and
 * descriptor, and that it reads `NotificationContentModel.category` and writes
 * `Notification.flags`: the visitor fails the build when it meets the class
 * without that method or that shape. A class renamed or moved is never met at
 * all, which `AwesomeAlarmFlagsPatchTest` catches — it runs the patched method
 * and fails when the class, the method or the patch is missing. The version
 * check above stops the build on any other awesome_notifications.
 *
 * **On upgrade:** `javap -c -p` the new AndroidAwnCore's
 * `me.carda.awesome_notifications.core.builders.NotificationBuilder`, check
 * `setCategoryFlags` still applies the Alarm flags the same way (or that the
 * plugin no longer does, and delete this), then update `verified` above.
 *
 * A class in this script rather than in buildSrc: it is the only one, and it
 * is read beside the one place that applies it.
 */
abstract class AwesomeAlarmFlagsPatch : AsmClassVisitorFactory<InstrumentationParameters.None> {
    companion object {
        const val TARGET = "me.carda.awesome_notifications.core.builders.NotificationBuilder"
        const val METHOD = "setCategoryFlags"
        const val DESCRIPTOR =
            "(Landroid/content/Context;Lme/carda/awesome_notifications/core/models/NotificationModel;Landroid/app/Notification;)V"
        const val MODEL = "me/carda/awesome_notifications/core/models/NotificationModel"
        const val CONTENT = "me/carda/awesome_notifications/core/models/NotificationContentModel"
        const val CATEGORY = "me/carda/awesome_notifications/core/enumerators/NotificationCategory"
    }

    override fun isInstrumentable(classData: ClassData): Boolean = classData.className == TARGET

    override fun createClassVisitor(
        classContext: ClassContext,
        nextClassVisitor: ClassVisitor,
    ): ClassVisitor = object : ClassVisitor(Opcodes.ASM9, nextClassVisitor) {
        private var found = false

        override fun visitMethod(
            access: Int,
            name: String,
            descriptor: String,
            signature: String?,
            exceptions: Array<out String>?,
        ): MethodVisitor {
            val next = super.visitMethod(access, name, descriptor, signature, exceptions)
            if (name != METHOD) return next
            check(descriptor == DESCRIPTOR) {
                "AwesomeAlarmFlagsPatch: $TARGET.$METHOD is now $descriptor, not $DESCRIPTOR"
            }
            found = true
            return object : MethodVisitor(Opcodes.ASM9, next) {
                private var readsCategory = false
                private var writesFlags = false

                // if (model.content.category == NotificationCategory.Alarm) return;
                override fun visitCode() {
                    super.visitCode()
                    val original = Label()
                    super.visitVarInsn(Opcodes.ALOAD, 2)
                    super.visitFieldInsn(Opcodes.GETFIELD, MODEL, "content", "L$CONTENT;")
                    super.visitFieldInsn(Opcodes.GETFIELD, CONTENT, "category", "L$CATEGORY;")
                    super.visitFieldInsn(Opcodes.GETSTATIC, CATEGORY, "Alarm", "L$CATEGORY;")
                    super.visitJumpInsn(Opcodes.IF_ACMPNE, original)
                    super.visitInsn(Opcodes.RETURN)
                    super.visitLabel(original)
                }

                override fun visitFieldInsn(opcode: Int, owner: String, name: String, descriptor: String) {
                    if (opcode == Opcodes.GETFIELD && owner == CONTENT && name == "category") readsCategory = true
                    if (opcode == Opcodes.PUTFIELD && owner == "android/app/Notification" && name == "flags") {
                        writesFlags = true
                    }
                    super.visitFieldInsn(opcode, owner, name, descriptor)
                }

                override fun visitEnd() {
                    check(readsCategory && writesFlags) {
                        "AwesomeAlarmFlagsPatch: $TARGET.$METHOD no longer reads the category and " +
                            "writes Notification.flags — re-verify the patch against this awesome version"
                    }
                    super.visitEnd()
                }
            }
        }

        override fun visitEnd() {
            check(found) { "AwesomeAlarmFlagsPatch: $TARGET has no $METHOD$DESCRIPTOR" }
            super.visitEnd()
        }
    }
}
