"
I am the facade over a Soil database that holds source entries (see SoilSourceRoot). I am not persisted myself.

I assign ids to new entries and write them to Soil. Inside #batchDuring: entries pile up in pending and are committed in one transaction at the end; reads see pending entries meanwhile, so a method's source can be read back before the batch commits.

	store := SoilSourceStore onPath: 'my.soil'.
	store open.
	id := store add: entry.
	store entryAt: id.
	store close.
"
Class {
	#name : 'SoilSourceStore',
	#superclass : 'Object',
	#instVars : [
		'path',
		'soil',
		'nextId',
		'pending',
		'batchDepth',
		'mutex'
	],
	#category : 'Soil-Sources-Core',
	#package : 'Soil-Sources',
	#tag : 'Core'
}

{ #category : 'instance creation' }
SoilSourceStore class >> onPath: aPathOrString [

	^ self new
		  path: aPathOrString asFileReference;
		  yourself
]

{ #category : 'adding' }
SoilSourceStore >> add: anEntry [
	"Give anEntry the next id and store it. Answer the id"

	^ mutex critical: [
		  | id |
		  id := nextId.
		  nextId := nextId + 1.
		  anEntry id: id.
		  pending at: id put: anEntry.
		  batchDepth = 0 ifTrue: [ self flush ].
		  id ]
]

{ #category : 'writing' }
SoilSourceStore >> batchDuring: aBlock [
	"Commit the entries added while aBlock runs in one transaction, when it ends"

	mutex critical: [ batchDepth := batchDepth + 1 ].
	^ aBlock ensure: [
		  mutex critical: [
			  batchDepth := batchDepth - 1.
			  batchDepth = 0 ifTrue: [ self flush ] ] ]
]

{ #category : 'opening' }
SoilSourceStore >> close [

	soil ifNil: [ ^ self ].
	self flush.
	soil close.
	soil := nil
]

{ #category : 'private' }
SoilSourceStore >> createDatabase [
	"The entries index is a skip list: the BTree of Soil fails when its root index page splits, past about 43000 integer keys"

	| db tx entries |
	db := Soil path: path.
	db initializeFilesystem.
	tx := db newTransaction.
	entries := (SoilIndexedDictionary newWithBackend: SoilSkipList)
		           keySize: 8;
		           maxLevel: 20;
		           yourself.
	tx makeRoot: entries.
	tx root: (SoilSourceRoot new
		 entries: entries;
		 nextId: 1;
		 formatVersion: 1;
		 yourself).
	tx commit.
	^ db
]

{ #category : 'enumerating' }
SoilSourceStore >> entriesDo: aBlock [
	"Evaluate aBlock with every entry, oldest first"

	self flush.
	self readDo: [ :root | root entries do: [ :each | aBlock value: each theNonSoilProxy ] ]
]

{ #category : 'accessing' }
SoilSourceStore >> entryAt: anId [

	^ self entryAt: anId ifAbsent: [ nil ]
]

{ #category : 'accessing' }
SoilSourceStore >> entryAt: anId ifAbsent: aBlock [

	| entry |
	mutex critical: [ pending at: anId ifPresent: [ :each | ^ each ] ].
	entry := self readDo: [ :root | (root entries at: anId ifAbsent: [ nil ]) ifNotNil: [ :proxy | proxy theNonSoilProxy ] ].
	^ entry ifNil: aBlock
]

{ #category : 'writing' }
SoilSourceStore >> flush [
	"Commit the pending entries in one transaction"

	mutex critical: [
		| tx root |
		pending ifEmpty: [ ^ self ].
		tx := soil newTransaction.
		root := tx root.
		pending keysAndValuesDo: [ :id :entry | root entries at: id put: entry ].
		root nextId: nextId.
		tx markDirty: root.
		tx commit.
		pending removeAll ]
]

{ #category : 'initialization' }
SoilSourceStore >> initialize [

	super initialize.
	mutex := Monitor new.
	pending := OrderedDictionary new.
	batchDepth := 0
]

{ #category : 'testing' }
SoilSourceStore >> isOpen [

	^ soil isNotNil and: [ soil isOpen ]
]

{ #category : 'accessing' }
SoilSourceStore >> nextId [

	^ nextId
]

{ #category : 'opening' }
SoilSourceStore >> open [

	self isOpen ifTrue: [ ^ self ].
	soil := path exists
		        ifTrue: [ (Soil path: path) open ]
		        ifFalse: [ self createDatabase ].
	nextId := self readDo: [ :root | root nextId ]
]

{ #category : 'accessing' }
SoilSourceStore >> path [

	^ path
]

{ #category : 'accessing' }
SoilSourceStore >> path: aFileReference [

	path := aFileReference
]

{ #category : 'printing' }
SoilSourceStore >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: path fullName;
		nextPut: $)
]

{ #category : 'private' }
SoilSourceStore >> readDo: aBlock [
	"Evaluate aBlock with the root of a read-only transaction. Answer what aBlock answers; it must not keep proxies, as the transaction ends here"

	| tx |
	tx := soil newReadOnlyTransaction.
	^ [ aBlock value: tx root ] ensure: [ tx abort ]
]

{ #category : 'accessing' }
SoilSourceStore >> size [
	"Answer the number of entries"

	^ nextId - 1
]

{ #category : 'accessing' }
SoilSourceStore >> soil [

	^ soil
]
