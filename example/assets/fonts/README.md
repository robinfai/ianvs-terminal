# Trail IDE icons

This font supplies Google Material Symbols Outlined at weight 300, optical size
20, grade 0 and fill 0 using Flutter's existing MaterialIcons codepoints. It
covers Trail and shared ianvs_design components without changing icon identities.
The original SDK font has fixed strokes; IconTheme.weight cannot change it.
The legacy asset filename is retained to preserve packaging references.

The pubspec intentionally disables automatic Material Icons inclusion and
registers this replacement explicitly. Flutter may warn that a dependency
requests Material Icons; the bundled font supplies that family. Enabling the
automatic font as well would duplicate the family.

Source: https://github.com/google/material-design-icons/tree/10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7/variablefont

Inputs: MaterialSymbolsOutlined[FILL,GRAD,opsz,wght].ttf and .codepoints,
downloaded 2026-10-31. SHA-256:

- TTF: f7837ba8573d9a7a74931618ced8307bc81f96d49af296bf6c8052c772ed5282
- Codepoints: a7404d9e5a1b63f496cf05ace45d386075886b5a7f123fba9f29527cb6006fde

Regenerate from repository root (Python with fonttools installed):

```sh
python tools/build_light_material_icons.py \
  /path/to/flutter/bin/cache/artifacts/material_fonts \
  /path/to/MaterialSymbolsOutlined.ttf \
  /path/to/MaterialSymbolsOutlined.codepoints \
  example/assets/fonts/TrailLightIcons.ttf --weight 300 --optical-size 20
```

Names absent from Symbols retain their original SDK outlines; the generated
fallback list is included. All icons currently referenced in example/lib have
a Symbols mapping. Both upstream licenses are included alongside this file.

## Workspace glyphs

The generator imports the approved 20-unit outlines from `workspace-icons.svg`.
Terminal, horizontal split, paste and running replace their Material aliases in
the host font, including shared Composer widgets. The command panel and AI
workspace use dedicated codepoints exposed by `AppIcons`. AI message markers
and keyboard shortcut hints retain their own symbols.

Use the icon design preview or `test/design/icon_design_capture_test.dart`
to inspect the production glyphs at 16, 20 and 24 px in both themes.
