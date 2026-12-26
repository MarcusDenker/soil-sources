# Soil-Sources

Keep the code of a Pharo image in a [Soil](https://github.com/ApptiveGrid/Soil) database instead of the `.sources` and `.changes` files.

Experimental. Needs Pharo 15 (it plugs into `SourcesManager`).

## Install

```smalltalk
Metacello new
	baseline: 'SoilSources';
	repository: 'github://MarcusDenker/soil-sources:master/src';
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
SoilCodeModel (root)   classes: name -> SoilCodeClass, packages: name -> SoilCodePackage
SoilCodePackage        name
SoilCodeClass          name, definition, package, tag, comment -> version, methods of both sides by selector
SoilCodeMethod         selector, protocol, version, extensionPackage
SoilCodeVersion        source, timestamp, protocol, prior, legacyPrior
```

It is kept up to date by what `SourcesManager` is told, and by code change announcements for packages and protocols.

It is not a log. What happened in which order is recorded by Epicea, which for now keeps its own files.

### Source pointers are object ids

A `CompiledMethod` keeps a 5-byte `sourcePointer`. For a source in Soil it has bit 39 set, and the rest is the index of the Soil object id of the `SoilCodeVersion`. Reading a source is one read by object id, without an index.

Pointers without that bit still point into `.sources`/`.changes`, and go to the `FilesSourcesManager` that was current at install. So old and new sources live side by side.

- `prior` links a version to the one before it. It also keeps old versions reachable: the garbage collection of Soil removes what the root does not reach, and does not know about pointers in an image. The versions of a removed method or class do become garbage, and an older image that still has the method loses its source if the database is collected.

### Writes are delayed

Epicea logs every change, so the database can be written later. A change waits up to 30 seconds (`SoilSourcesManager class>>defaultWindow`), and all changes of that time are written in one transaction by `SoilCodeWriter`, a Soil resident. It flushes Epicea first, so the log is on disk before the database.

- Soil assigns object ids in the commit. A waiting version has a provisional index (bit 38 set), so its timestamp and protocol can be read. The method also keeps its source as the property `#source`.
- Changes are written at once if Epicea is disabled, or with `SoilSourcesManager current store window: nil`. Trait methods are always written at once, together with all that is waiting, as their copies in the users take over the pointer.
- Saving the image, quitting, asking for the versions of a method and the end of a Monticello load write what is waiting.
- A change that can not be written keeps waiting and is tried again. It is also kept in a saved image.

## Measured (Pharo 15 on an M-series Mac, 160k methods)

| | files | Soil, at once | Soil, delayed | later write |
|---|---|---|---|---|
| compile 1000 methods in classes of 25 to 50 | 249 ms | 750 ms | 120 ms | 109 ms |
| add 50 methods to a class of 1000 | 15 ms | 1900 ms | 10 ms | 45 ms |

| | files | Soil |
|---|---|---|
| 20k random sources | 285 ms | 215 ms |
| 5k timestamps | 1140 ms | 54 ms |
| size | 53 MB | 131 MB |

A read from Soil takes about 10 µs for any length, while the files get slower with the length of the source:

| length of the source | files | Soil |
|---|---|---|
| up to 100 characters | 7.7 µs | 10.3 µs |
| 101 to 200 | 11.3 µs | 10.3 µs |
| 201 to 500 | 18.0 µs | 10.7 µs |
| 501 to 1000 | 32.7 µs | 10.4 µs |
| more than 1000 | 70.0 µs | 9.7 µs |

This needs a Soil with [#1452](https://github.com/ApptiveGrid/Soil/pull/1452) (merged on 2026-12-26). Before, 20k random sources took 301 ms.

`importAll` takes about 55 s.

## Known issues

- Writing a very large class is slow (12 ms at 500 methods, 38 ms at 1000): serializing a cluster takes quadratic time in the number of its references (`SoilNewClusterVersion>>referenceTo:for:`). Fix: [Soil #1453](https://github.com/ApptiveGrid/Soil/pull/1453).
- The indexes of classes and packages use `SoilBTree`. `garbageCollect` needs a Soil with [#1455](https://github.com/ApptiveGrid/Soil/pull/1455) (merged on 2026-12-26) for that, so update Soil if the image already has an older one. Databases from before keep their skip lists and still work.
- The database can be ahead of the image: changes are written although the image is then not saved.
- Epicea does not log Metacello loads by default (`EpMonitor shouldLogMetacelloLoading`).
- `FilesSourcesManager` still starts as the fallback, and creates empty `.sources`/`.changes` files if they are missing.

## License

[MIT](LICENSE)
