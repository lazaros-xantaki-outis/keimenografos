import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    await CBuilder.library(
      name: input.packageName,
      assetName: 'editor_core.dart',
      sources: ['src/editor_core.c'],
    ).run(input: input, output: output);
  });
}
