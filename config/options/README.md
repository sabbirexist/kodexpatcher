# Patch options

Optional Morphe options files, one per app, named in `config/apps.json` (`options_file`). A file is only used when it exists, so this directory can stay empty.

Generate one from the current patches bundle:

```bash
make options APP=youtube
```

Then edit it: set `"enabled": false` for patches you don't want and change option values where needed. See [docs/CONFIGURATION.md](../../docs/CONFIGURATION.md#patch-options).
