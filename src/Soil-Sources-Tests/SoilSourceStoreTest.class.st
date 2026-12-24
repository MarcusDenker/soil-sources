Class {
	#name : 'SoilSourceStoreTest',
	#superclass : 'TestCase',
	#instVars : [
		'path',
		'store'
	],
	#category : 'Soil-Sources-Tests',
	#package : 'Soil-Sources-Tests'
}

{ #category : 'helpers' }
SoilSourceStoreTest >> add: aString to: aSelector [
	"Answer the index of the new version, a provisional one if it is still waiting"

	| result |
	self write: aString to: aSelector pointing: [ :index | result := index ].
	^ result
]

{ #category : 'running' }
SoilSourceStoreTest >> reopen [

	store close.
	store := (SoilSourceStore onPath: path) open
]

{ #category : 'running' }
SoilSourceStoreTest >> setUp [

	super setUp.
	path := FileLocator temp / ('soil-sources-test-' , UUID new asString36).
	store := (SoilSourceStore onPath: path) open
]

{ #category : 'helpers' }
SoilSourceStoreTest >> sourcesFrom: anIndex [

	^ Array streamContents: [ :stream | store versionsFrom: anIndex do: [ :version | stream nextPut: version source ] ]
]

{ #category : 'running' }
SoilSourceStoreTest >> tearDown [

	store close.
	path ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
SoilSourceStoreTest >> testBatchIsWrittenInOrderAtTheEnd [

	| index |
	store batchDuring: [
		self add: 'bar ^ 1' to: #bar.
		self write: 'bar ^ 2' to: #bar pointing: [ :new | index := new ].
		self assert: (store isProvisional: index).
		self assert: (store versionAt: index) source equals: 'bar ^ 2' ].
	self deny: (store isProvisional: index).
	self assert: (self sourcesFrom: index) equals: #( 'bar ^ 2' 'bar ^ 1' )
]

{ #category : 'tests' }
SoilSourceStoreTest >> testCloseWritesWaitingChanges [

	| index |
	self useEpicea.
	store window: 1 hour.
	self write: 'bar ^ 1' to: #bar pointing: [ :new | index := new ].
	self assert: (store isProvisional: index).
	self reopen.
	self assert: (store versionAt: index) source equals: 'bar ^ 1'
]

{ #category : 'tests' }
SoilSourceStoreTest >> testFailedChangeIsTriedAgain [

	| works index |
	works := false.
	self
		should: [
			store write: [ :model :transaction |
				works ifFalse: [ self error: 'broken' ].
				model ensurePackageNamed: 'Late' ] ]
		raise: Error.
	self should: [ self write: 'bar ^ 1' to: #bar pointing: [ :new | index := new ] ] raise: Error.
	"the other change was written"
	self deny: (store isProvisional: index).
	self assert: (store versionAt: index) source equals: 'bar ^ 1'.
	self assert: store hasPendingChanges.
	works := true.
	store flush.
	self deny: store hasPendingChanges.
	store readModelDo: [ :model | self assert: (model packageNamed: 'Late') name equals: 'Late' ]
]

{ #category : 'tests' }
SoilSourceStoreTest >> testMissingVersion [

	self assert: (store versionAt: 4711) isNil
]

{ #category : 'tests' }
SoilSourceStoreTest >> testModelHoldsCurrentState [

	self add: 'bar ^ 1' to: #bar.
	self add: 'bar ^ 2' to: #bar.
	self add: 'baz ^ 3' to: #baz.
	self reopen.
	store readModelDo: [ :model |
		| class |
		class := model classNamed: #Foo.
		self assertCollection: (class methodsOfSide: false) keys hasSameElements: #( #bar #baz ).
		self assertEmpty: (class methodsOfSide: true).
		self assert: (model methodNamed: #bar isMeta: false inClassNamed: #Foo) version source equals: 'bar ^ 2'.
		self assert: (model classNamed: #Unknown) isNil ]
]

{ #category : 'tests' }
SoilSourceStoreTest >> testPriorVersions [

	| index |
	self add: 'bar ^ 1' to: #bar.
	self add: 'bar ^ 2' to: #bar.
	self reopen.
	index := self add: 'bar ^ 3' to: #bar.
	self assert: (self sourcesFrom: index) equals: #( 'bar ^ 3' 'bar ^ 2' 'bar ^ 1' )
]

{ #category : 'tests' }
SoilSourceStoreTest >> testReopenKeepsWaitingChanges [
	"An image saved while the database could not be written"

	| index |
	self useEpicea.
	store window: 1 hour.
	self write: 'bar ^ 1' to: #bar pointing: [ :new | index := new ].
	store soil close.
	store reopen.
	self assert: (store versionAt: index) source equals: 'bar ^ 1'.
	store flush.
	self deny: (store isProvisional: index).
	self assert: (store versionAt: index) source equals: 'bar ^ 1'
]

{ #category : 'tests' }
SoilSourceStoreTest >> testVersionSurvivesReopen [

	| index version |
	index := self add: 'bar ^ 42' to: #bar.
	self reopen.
	version := store versionAt: index.
	self assert: version source equals: 'bar ^ 42'.
	self assert: version timestamp equals: 'stamp'.
	self assert: version protocol equals: #accessing
]

{ #category : 'tests' }
SoilSourceStoreTest >> testVersionsSurviveGarbageCollection [

	| index |
	self add: 'bar ^ 1' to: #bar.
	index := self add: 'bar ^ 2' to: #bar.
	store soil garbageCollect.
	self assert: (self sourcesFrom: index) equals: #( 'bar ^ 2' 'bar ^ 1' ).
	self reopen.
	self assert: (self sourcesFrom: index) equals: #( 'bar ^ 2' 'bar ^ 1' )
]

{ #category : 'tests' }
SoilSourceStoreTest >> testWindowDelaysWrites [

	| index |
	self useEpicea.
	store window: 200 milliSeconds.
	self write: 'bar ^ 1' to: #bar pointing: [ :new | index := new ].
	self write: 'bar ^ 2' to: #bar pointing: [ :new | index := new ].
	self assert: (store isProvisional: index).
	self assert: (store versionAt: index) source equals: 'bar ^ 2'.
	self waitUntil: [ store hasPendingChanges not ].
	self assert: store writer stepCount equals: 1.
	self deny: (store isProvisional: index).
	self assert: (self sourcesFrom: index) equals: #( 'bar ^ 2' 'bar ^ 1' )
]

{ #category : 'helpers' }
SoilSourceStoreTest >> useEpicea [
	"Without Epicea writes are not delayed"

	(EpMonitor hasCurrent and: [ EpMonitor current isEnabled ]) ifFalse: [ self skip: 'Epicea is not enabled' ]
]

{ #category : 'helpers' }
SoilSourceStoreTest >> waitUntil: aBlock [

	100 timesRepeat: [
		aBlock value ifTrue: [ ^ self ].
		20 milliSeconds wait ].
	self fail: 'Waited too long'
]

{ #category : 'helpers' }
SoilSourceStoreTest >> write: aString to: aSelector pointing: aBlock [

	| version |
	version := SoilCodeVersion new
		           source: aString;
		           protocol: #accessing;
		           timestamp: 'stamp';
		           yourself.
	store
		write: [ :model :transaction |
			model
				addVersion: version
				toMethod: aSelector
				isMeta: false
				inClassNamed: #Foo
				in: transaction ]
		version: version
		pointing: aBlock
]
