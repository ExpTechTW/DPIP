import 'dart:ui' as ui;

/// Float uniforms by index, which is how every shader in DPIP is fed.
///
/// Flutter 3.51 deprecates [ui.FragmentShader.setFloat] in favour of uniforms
/// looked up by name (`getUniformFloat`, `getUniformVec2`, …). The index form
/// still works, and moving over is a change of its own rather than part of an
/// SDK bump: a named slot has to be looked up once and kept with its shader,
/// or every frame searches the shader's uniform table once per uniform — and
/// the sky painter alone writes more than fifty of them a frame.
///
/// Until then every write goes through here, so the one deprecated call is in
/// one place and the shaders still to move are the callers of [setFloatAt].
extension FragmentShaderFloats on ui.FragmentShader {
  /// [ui.FragmentShader.setFloat], unchanged.
  @pragma('vm:prefer-inline')
  void setFloatAt(int index, double value) =>
      // ignore: deprecated_member_use
      setFloat(index, value);
}
