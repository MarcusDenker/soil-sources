"
I am the facade over the Soil database that holds the code (see SoilCodeModel). I am not persisted myself.

A change is a block that gets the model and the transaction. It answers the SoilCodeVersion it added, or nil if it added none. A new version has its object id only once it is committed, so a second block gets the index of that id after the commit:

	store
		write: [ :model :transaction | model addVersion: ... in: transaction ]
		whenCommitted: [ :index | ... ].
	(store versionAt: index) source.

Between #beginBatch and #endBatch changes are collected, and written in one transaction at the end.
"
Class {
	#name : 'SoilSourceStore',
	#superclass : 'Object',
	#instVars : [
		'path',
		'soil',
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

{ #category : 'writing' }
SoilSourceStore >> batchDuring: aBlock [
	"Write the changes made while aBlock runs in one transaction, when it ends"

	self beginBatch.
	^ aBlock ensure: [ self endBatch ]
]

{ #category : 'writing' }
SoilSourceStore >> beginBatch [

	mutex critical: [ batchDepth := batchDepth + 1 ]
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

	| db tx model |
	db := Soil path: path.
	db initializeFilesystem.
	tx := db newTransaction.
	model := SoilCodeModel new.
	tx root: model.
	model initializeIn: tx.
	tx commit.
	^ db
]

{ #category : 'writing' }
SoilSourceStore >> endBatch [

	mutex critical: [
		batchDepth := batchDepth - 1.
		batchDepth = 0 ifTrue: [ self flush ] ]
]

{ #category : 'writing' }
SoilSourceStore >> flush [
	"Write the pending changes in one transaction. If that fails none is written and none is kept.
	The ids are taken before the commit, as the transaction forgets its objects, and get their index in it"

	mutex critical: [
		| changes tx ids |
		pending ifNotEmpty: [
			changes := pending.
			pending := OrderedCollection new.
			tx := soil newTransaction.
			[
				ids := changes collect: [ :each | (each key value: tx root value: tx) ifNotNil: [ :version | tx objectIdOf: version ] ].
				tx commit ] ifCurtailed: [ tx isAborted ifFalse: [ tx abort ] ].
			changes with: ids do: [ :each :id | id ifNotNil: [ each value value: id index ] ] ] ]
]

{ #category : 'initialization' }
SoilSourceStore >> initialize [

	super initialize.
	mutex := Monitor new.
	pending := OrderedCollection new.
	batchDepth := 0
]

{ #category : 'testing' }
SoilSourceStore >> isOpen [

	^ soil isNotNil and: [ soil isOpen ]
]

{ #category : 'opening' }
SoilSourceStore >> open [

	self isOpen ifTrue: [ ^ self ].
	soil := path exists
		        ifTrue: [ (Soil path: path) open ]
		        ifFalse: [ self createDatabase ]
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

{ #category : 'reading' }
SoilSourceStore >> readDo: aBlock [
	"Evaluate aBlock with a read-only transaction and answer its value, which must not hold proxies: the transaction ends here"

	| tx |
	tx := soil newReadOnlyTransaction.
	^ [ aBlock value: tx ] ensure: [ tx abort ]
]

{ #category : 'reading' }
SoilSourceStore >> readModelDo: aBlock [

	^ self readDo: [ :tx | aBlock value: tx root ]
]

{ #category : 'accessing' }
SoilSourceStore >> soil [

	^ soil
]

{ #category : 'reading' }
SoilSourceStore >> versionAt: anIndex [
	"Answer the SoilCodeVersion with that object index, or nil. To follow its prior use #versionsFrom:do:"

	^ self readDo: [ :tx | self versionAt: anIndex in: tx ]
]

{ #category : 'private' }
SoilSourceStore >> versionAt: anIndex in: aTransaction [

	^ [ aTransaction objectWithId: (SoilObjectId segment: 1 index: anIndex) ]
		  on: SoilIndexOutOfRange
		  do: [ nil ]
]

{ #category : 'reading' }
SoilSourceStore >> versionsFrom: anIndex do: aBlock [
	"Evaluate aBlock with the version at anIndex and those before it, newest first"

	self readDo: [ :tx |
		| version |
		version := self versionAt: anIndex in: tx.
		[ version isNil ] whileFalse: [
			aBlock value: version.
			version := version prior theNonSoilProxy ] ]
]

{ #category : 'writing' }
SoilSourceStore >> write: aChangeBlock [

	self write: aChangeBlock whenCommitted: [ :index |  ]
]

{ #category : 'writing' }
SoilSourceStore >> write: aChangeBlock whenCommitted: aBlock [
	"aChangeBlock gets the model and the transaction and answers the version it added, or nil. aBlock gets the object index of that version after the commit"

	mutex critical: [
		pending add: aChangeBlock -> aBlock.
		batchDepth = 0 ifTrue: [ self flush ] ]
]
