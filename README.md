# Soil-Sources

Keep the source code of a Pharo image in a [Soil](https://github.com/ApptiveGrid/Soil) database instead of the `.sources` and `.changes` files.

Experimental. Needs Pharo 15 (it plugs into `SourcesManager`).

## Install

```smalltalk
Metacello new
	baseline: 'SoilSources';
	repository: 'tonel:///path/to/soil-sources/src';
	onConflictUseLoaded;
	load.

SoilSourcesManager install.            "from now on new code goes to Soil"
SoilSourcesManager current importAll.  "optional: move all existing sources into Soil too"
```

The database is a directory next to the image, `<image name>.soil`. *Save as* copies it.

To go back:

```smalltalk
SoilSourcesManager uninstall.  "writes the Soil sources back to .changes, restores FilesSourcesManager"
```

## Model

The database is a log of entries, like `.changes`, but made of objects:

| Entry | Holds | Replaces |
|---|---|---|
| `SoilMethodSourceEntry` | class, side, selector, protocol, source, timestamp, prior | a method chunk |
| `SoilClassCommentEntry` | class, comment, timestamp, prior | a comment chunk |
| `SoilClassDefinitionEntry` | class, definition string | a class definition do-it |
| `SoilClassRemovedEntry`, `SoilClassRenamedEntry`, `SoilMethodRemovedEntry` | what was removed or renamed | the matching do-its |

Every entry gets an increasing integer id and is stored in an on-disk index (`SoilSourceRoot>>entries`). `prior` is the source pointer of the previous version, so the version browser can walk the history.

### Source pointers

A `CompiledMethod` keeps a 5-byte `sourcePointer` in its trailer. `SoilSourcesManager` hands out pointers with bit 39 set; the rest is the entry id. Pointers without that bit still point into `.sources`/`.changes`, and the manager forwards them to the `FilesSourcesManager` that was current at install. So the manager can be installed in a running image, and old and new sources live side by side.

### Writing

Each compile is its own Soil transaction. `deferFlushDuring:`, which Monticello loads use, commits the whole load in one transaction. Reads see entries that are not committed yet.

## Measured (Pharo 15, M-series Mac)

- `importAll`: 168k entries in about 46 s, mostly spent reading the old files. The database is 127 MB, while `.sources` + `.changes` are 53 MB.
- A random read of one entry takes about 0.1 ms.

## Known issues

- The index uses the `SoilSkipList` backend: `SoilBTree` fails with "store already has page with key N" once it holds 43,179 integer keys (when its root index page splits).
- `FilesSourcesManager` still starts as the fallback, and it creates empty `.sources`/`.changes` files if they are missing.
- `importAll` copies only the current version; older versions stay in `.changes`, reachable through `prior` while the file is there.
