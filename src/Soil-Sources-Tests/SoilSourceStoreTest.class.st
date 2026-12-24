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
	"Answer the index of the new version, nil if it is not committed yet"

	| result |
	store
		write: [ :model :transaction |
			model
				addVersion: (SoilCodeVersion new
					 source: aString;
					 protocol: #accessing;
					 timestamp: 'stamp';
					 yourself)
				toMethod: aSelector
				isMeta: false
				inClassNamed: #Foo
				in: transaction ]
		whenCommitted: [ :index | result := index ].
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
		self assert: (self add: 'bar ^ 1' to: #bar) isNil.
		store
			write: [ :model :transaction |
				model
					addVersion: (SoilCodeVersion new
						 source: 'bar ^ 2';
						 yourself)
					toMethod: #bar
					isMeta: false
					inClassNamed: #Foo
					in: transaction ]
			whenCommitted: [ :committed | index := committed ].
		self assert: index isNil ].
	self assert: (self sourcesFrom: index) equals: #( 'bar ^ 2' 'bar ^ 1' )
]

{ #category : 'tests' }
SoilSourceStoreTest >> testFailedChangeLeavesStoreUsable [

	self should: [ store write: [ :model :transaction | self error: 'broken' ] ] raise: Error.
	self assert: (store versionAt: (self add: 'bar ^ 1' to: #bar)) source equals: 'bar ^ 1'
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
