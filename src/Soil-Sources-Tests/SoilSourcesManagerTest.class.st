"
I test SoilSourcesManager on a temporary database. Tests that compile make me the current manager for their duration and remove what they compiled, so no method keeps a pointer into the temporary database.
"
Class {
	#name : 'SoilSourcesManagerTest',
	#superclass : 'TestCase',
	#instVars : [
		'path',
		'manager',
		'previous'
	],
	#category : 'Soil-Sources-Tests',
	#package : 'Soil-Sources-Tests'
}

{ #category : 'helpers' }
SoilSourcesManagerTest >> compile: aString [

	^ self whileCurrentDo: [ SoilSourcesTestTarget >> (SoilSourcesTestTarget compile: aString classified: 'test') ]
]

{ #category : 'running' }
SoilSourcesManagerTest >> setUp [

	super setUp.
	path := FileLocator temp / ('soil-sources-test-' , UUID new asString36).
	previous := SourcesManager current.
	manager := SoilSourcesManager new
		           fallback: previous;
		           databasePath: path;
		           openStore;
		           yourself
]

{ #category : 'running' }
SoilSourcesManagerTest >> tearDown [

	SourcesManager current: previous.
	SoilSourcesTestTarget selectors do: [ :each | SoilSourcesTestTarget removeSelectorSilently: each ].
	SoilSourcesTestTarget class selectors do: [ :each | SoilSourcesTestTarget class removeSelectorSilently: each ].
	manager closeStore.
	path ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testBatchedCompilation [

	| methods |
	self whileCurrentDo: [
		methods := manager deferFlushDuring: [
			           (1 to: 10) collect: [ :i |
				           | selector |
				           selector := SoilSourcesTestTarget compile: 'm' , i printString , ' ^ ' , i printString classified: 'test'.
				           SoilSourcesTestTarget >> selector ] ] ].
	manager
		closeStore;
		openStore.
	self assert: (manager sourceCodeAt: methods last sourcePointer) equals: 'm10 ^ 10'
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testClassComment [

	| pointer |
	pointer := SoilSourcesTestTarget commentSourcePointer.
	[
		self whileCurrentDo: [
			SoilSourcesTestTarget comment: 'A new comment' stamp: 'a stamp'.
			self assert: (manager isSoilPointer: SoilSourcesTestTarget commentSourcePointer).
			self assert: SoilSourcesTestTarget comment equals: 'A new comment'.
			self assert: SoilSourcesTestTarget commentStamp equals: 'a stamp' ] ] ensure: [
		SoilSourcesTestTarget commentSourcePointer: pointer ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testCompiledMethodGoesToSoil [

	| method entry |
	method := self compile: 'answer ^ 42'.
	self assert: (manager isSoilPointer: method sourcePointer).
	entry := manager entryAt: method sourcePointer.
	self assert: entry source equals: 'answer ^ 42'.
	self assert: entry selector equals: #answer.
	self assert: entry className equals: #SoilSourcesTestTarget.
	self deny: entry isMeta.
	self assert: entry protocol equals: 'test'.
	self whileCurrentDo: [
		self assert: method sourceCode equals: 'answer ^ 42'.
		self assert: method timeStamp equals: entry timestamp.
		self deny: method timeStamp isEmpty ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testLegacySourcesGoToFallback [

	| method |
	method := Object >> #printString.
	self assert: (manager sourceCodeAt: method sourcePointer) equals: method sourceCode.
	self assert: (manager timeStampAt: method sourcePointer) equals: method timeStamp
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testMethodRemovalIsLogged [

	| method entries |
	method := self compile: 'answer ^ 42'.
	self whileCurrentDo: [ SoilSourcesTestTarget removeSelector: #answer ].
	entries := OrderedCollection new.
	manager store entriesDo: [ :each | entries add: each ].
	self assert: entries last class equals: SoilMethodRemovedEntry.
	self assert: entries last selector equals: #answer.
	self assert: entries last lastSourcePointer equals: method sourcePointer
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testPointersAreTagged [

	self deny: (manager isSoilPointer: (Object >> #printString) sourcePointer).
	self assert: (manager isSoilPointer: (manager pointerForId: 1)).
	self assert: (manager idFromPointer: (manager pointerForId: 17)) equals: 17.
	self assert: (manager pointerForId: 1) < (1 << (CompiledMethod trailerSize * 8))
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testSourceSurvivesReopen [

	| method |
	method := self compile: 'answer ^ 42'.
	manager
		closeStore;
		openStore.
	self assert: (manager sourceCodeAt: method sourcePointer) equals: 'answer ^ 42'
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testVersionsAreChained [

	| method versions |
	self compile: 'answer ^ 1'.
	method := self compile: 'answer ^ 2'.
	versions := manager changeRecordsFor: method.
	self assert: (versions collect: [ :each | each string ]) asArray equals: #( 'answer ^ 2' 'answer ^ 1' ).
	self assert: versions first asRingDefinition sourceCode equals: 'answer ^ 2'
]

{ #category : 'helpers' }
SoilSourcesManagerTest >> whileCurrentDo: aBlock [

	SourcesManager current: manager.
	^ aBlock ensure: [ SourcesManager current: previous ]
]
