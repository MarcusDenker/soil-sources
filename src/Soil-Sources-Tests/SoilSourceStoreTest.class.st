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
SoilSourceStoreTest >> methodEntry: aString [

	^ SoilMethodSourceEntry new
		  className: #Foo;
		  isMeta: false;
		  selector: #bar;
		  protocol: #accessing;
		  source: aString;
		  timestamp: 'stamp';
		  yourself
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

{ #category : 'running' }
SoilSourceStoreTest >> tearDown [

	store close.
	path ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
SoilSourceStoreTest >> testAddAssignsIncreasingIds [

	| first second |
	first := store add: (self methodEntry: 'bar ^ 1').
	second := store add: (self methodEntry: 'bar ^ 2').
	self assert: first equals: 1.
	self assert: second equals: 2.
	self assert: store size equals: 2
]

{ #category : 'tests' }
SoilSourceStoreTest >> testBatchIsReadableBeforeCommit [

	store batchDuring: [
		| id |
		id := store add: (self methodEntry: 'bar ^ 1').
		self assert: (store entryAt: id) source equals: 'bar ^ 1' ].
	self reopen.
	self assert: (store entryAt: 1) source equals: 'bar ^ 1'
]

{ #category : 'tests' }
SoilSourceStoreTest >> testEntriesDo [

	| sources |
	store add: (self methodEntry: 'bar ^ 1').
	store add: (SoilClassCommentEntry new
		 className: #Foo;
		 comment: 'A comment';
		 yourself).
	sources := OrderedCollection new.
	store entriesDo: [ :each | sources add: each string ].
	self assert: sources asArray equals: #( 'bar ^ 1' 'A comment' )
]

{ #category : 'tests' }
SoilSourceStoreTest >> testEntrySurvivesReopen [

	| id entry |
	id := store add: (self methodEntry: 'bar ^ 42').
	self reopen.
	entry := store entryAt: id.
	self assert: entry source equals: 'bar ^ 42'.
	self assert: entry selector equals: #bar.
	self assert: entry id equals: id
]

{ #category : 'tests' }
SoilSourceStoreTest >> testIdsContinueAfterReopen [

	store add: (self methodEntry: 'bar ^ 1').
	self reopen.
	self assert: (store add: (self methodEntry: 'bar ^ 2')) equals: 2
]

{ #category : 'tests' }
SoilSourceStoreTest >> testMissingEntry [

	self assert: (store entryAt: 4711) isNil
]
