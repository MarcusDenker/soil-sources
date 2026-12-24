# Soil-Sources

Keep the code of a Pharo image in a [Soil](https://github.com/ApptiveGrid/Soil) database instead of the `.sources` and `.changes` files.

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

The database holds the current state of the code as objects:

```
SoilCodeModel (root)   classes: name -> SoilCodeClass
SoilCodeClass          name, definition, comment -> version, methods of both sides by selector
SoilCodeMethod         selector, protocol, version
SoilCodeVersion        source, timestamp, protocol, prior, legacyPrior
```

It is not a log. What happened in which order is recorded by Epicea, which for now keeps its own files.

### Source pointers are object ids

A `CompiledMethod` keeps a 5-byte `sourcePointer`. For a source in Soil it has bit 39 set, and the rest is the index of the Soil object id of the `SoilCodeVersion`. Reading a source is one read by object id, without an index.

Pointers without that bit still point into `.sources`/`.changes`, and go to the `FilesSourcesManager` that was current at install. So old and new sources live side by side.

- `prior` links a version to the one before it. It also keeps old versions reachable: the garbage collection of Soil removes what the root does not reach, and does not know about pointers in an image. The versions of a removed method or class do become garbage, and an older image that still has the method loses its source if the database is collected.
- Soil assigns object ids in the commit. In a batch (`deferFlushDuring:`, used by Monticello loads) a method keeps its source as the property `#source` until then. Trait methods and class comments are committed at once.

## Measured (Pharo 15 on an M-series Mac, 160k methods)

| | files | Soil |
|---|---|---|
| 20k random sources | 257 ms | 282 ms |
| 5k timestamps | 1158 ms | 70 ms |
| compile 1000 methods | 260 ms | 730 ms |
| compile 1000 methods in a batch | 170 ms | 245 ms |
| size | 53 MB | 129 MB |

`importAll` takes about 55 s.

## Known issues

- Adding a method to a very large class is slow (12 ms at 500 methods, 38 ms at 1000): serializing a cluster takes quadratic time in the number of its references (`SoilNewClusterVersion>>referenceTo:for:`).
- The index of classes uses `SoilSkipList`, as `garbageCollect` fails on a database with a `SoilBTree` index (`SoilBTree` has no `acceptSoil:`).
- The model is updated by what `SourcesManager` is told. Moving a method to another protocol without compiling it, and packages, are not recorded.
- `FilesSourcesManager` still starts as the fallback, and creates empty `.sources`/`.changes` files if they are missing.
