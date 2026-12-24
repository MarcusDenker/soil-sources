"
I am the facade over the Soil database that holds the code (see SoilCodeModel). I am not persisted myself.

A change is a block that gets the model and the transaction. If it adds a SoilCodeVersion, that version has its object id only once it is committed. Until then it can be read with a provisional index. The point block is told both, first the provisional and later the final index:

	store
		write: [ :model :transaction | model addVersion: version ... in: transaction ]
		version: version
		pointing: [ :index | ... ].
	(store versionAt: index) source.

When changes are written:
- without a window: at once
- with a window (see #window:): together, by a SoilCodeWriter, when the window is over
- between #beginBatch and #endBatch: together, at the end
#flush writes what is waiting. A change that can not be written keeps waiting and is tried again at the next flush.
"
Class {
	#name : 'SoilSourceStore',
	#superclass : 'Object',
	#instVars : [
		'path',
		'soil',
		'pending',
		'batchDepth',
		'mutex',
		'pendingVersions',
		'lastProvisional',
		'window',
		'supervisor'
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

{ #category : 'private' }
SoilSourceStore >> addChange: aChange [

	mutex critical: [
		aChange version ifNotNil: [ :version |
			lastProvisional := lastProvisional + 1.
			aChange provisionalIndex: self provisionalTag + lastProvisional.
			pendingVersions at: aChange provisionalIndex put: version.
			aChange pointBlock value: aChange provisionalIndex ].
		pending add: aChange.
		batchDepth = 0 ifTrue: [ self noteChange ] ]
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
	"The writer is terminated and not asked to stop, as this has to work while the image shuts down. It can not be in the middle of a write: that needs the mutex"

	soil ifNil: [ ^ self ].
	mutex critical: [
		[ self flush ] ensure: [
			self stopWriter.
			soil close.
			soil := nil ] ]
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
	"Write the waiting changes in one transaction. If that fails try them one by one. The ones that fail keep waiting, and the last error is signaled"

	mutex critical: [
		| changes failure |
		pending ifNotEmpty: [
			self isOpen ifFalse: [ self error: 'The database is not open' ].
			changes := pending.
			pending := OrderedCollection new.
			(self tryToCommit: changes) ifNotNil: [
				changes do: [ :each |
					(self tryToCommit: { each }) ifNotNil: [ :error |
						failure := error.
						pending add: each ] ] ].
			failure ifNotNil: [
				self error: ('Could not write {1} changes: {2}' format: {
					 pending size.
					 failure description }) ] ] ]
]

{ #category : 'testing' }
SoilSourceStore >> hasPendingChanges [

	^ pending isNotEmpty
]

{ #category : 'initialization' }
SoilSourceStore >> initialize [

	super initialize.
	mutex := Monitor new.
	pending := OrderedCollection new.
	pendingVersions := Dictionary new.
	lastProvisional := 0.
	batchDepth := 0
]

{ #category : 'testing' }
SoilSourceStore >> isOpen [

	^ soil isNotNil and: [ soil isOpen ]
]

{ #category : 'testing' }
SoilSourceStore >> isProvisional: anIndex [

	^ anIndex >= self provisionalTag
]

{ #category : 'testing' }
SoilSourceStore >> mayDelay [
	"Changes may wait only while Epicea logs them"

	^ window isNotNil and: [ self isOpen and: [ EpMonitor hasCurrent and: [ EpMonitor current isEnabled ] ] ]
]

{ #category : 'private - writer' }
SoilSourceStore >> noteChange [

	self mayDelay ifFalse: [ ^ self flush ].
	supervisor ifNil: [ self startWriter ].
	self writer noteWork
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

{ #category : 'accessing' }
SoilSourceStore >> provisionalTag [
	"The index of a version that is not committed yet has this bit set"

	^ 1 << 38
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

{ #category : 'opening' }
SoilSourceStore >> reopen [
	"After the image was started: the Soil instance and the processes saved in it are stale. The changes still waiting are kept"

	self stopWriter.
	mutex := Monitor new.
	batchDepth := 0.
	soil := nil.
	self open
]

{ #category : 'accessing' }
SoilSourceStore >> soil [

	^ soil
]

{ #category : 'private - writer' }
SoilSourceStore >> startWriter [

	supervisor := soil newResidentSupervisor.
	supervisor addResident: (SoilCodeWriter new
		 store: self;
		 window: window;
		 yourself).
	self readDo: [ :tx | supervisor startAllIn: tx tickEvery: 1 minute reportEvery: 1 hour ]
]

{ #category : 'private - writer' }
SoilSourceStore >> stopWriter [

	supervisor ifNil: [ ^ self ].
	supervisor stopTick.
	supervisor residents do: [ :each | each terminateProcesses ].
	supervisor := nil
]

{ #category : 'private' }
SoilSourceStore >> tryToCommit: changes [
	"Answer the error if there was one, else nil"

	| tx ids |
	tx := soil newTransaction.
	[
		changes do: [ :each | each block value: tx root value: tx ].
		"The ids are taken before the commit, as the transaction forgets its objects. They get their index in it"
		ids := changes collect: [ :each | each version ifNotNil: [ :version | tx objectIdOf: version ] ].
		tx commit ]
		on: Error
		do: [ :error |
			tx isAborted ifFalse: [ tx abort ].
			^ error ].
	changes with: ids do: [ :each :id |
		id ifNotNil: [
			each pointBlock value: id index.
			pendingVersions removeKey: each provisionalIndex ] ].
	^ nil
]

{ #category : 'reading' }
SoilSourceStore >> versionAt: anIndex [
	"Answer the SoilCodeVersion with that index, or nil. To follow its prior use #versionsFrom:do:"

	(self isProvisional: anIndex) ifTrue: [ ^ pendingVersions at: anIndex ifAbsent: [ nil ] ].
	^ self readDo: [ :tx | self versionAt: anIndex in: tx ]
]

{ #category : 'private' }
SoilSourceStore >> versionAt: anIndex in: aTransaction [

	(self isProvisional: anIndex) ifTrue: [ ^ pendingVersions at: anIndex ifAbsent: [ nil ] ].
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

{ #category : 'accessing' }
SoilSourceStore >> window [

	^ window
]

{ #category : 'accessing' }
SoilSourceStore >> window: aDurationOrNil [
	"How long changes may wait to be written together. nil writes each at once"

	mutex critical: [
		self stopWriter.
		window := aDurationOrNil.
		self hasPendingChanges ifTrue: [ self noteChange ] ]
]

{ #category : 'writing' }
SoilSourceStore >> write: aChangeBlock [
	"aChangeBlock gets the model and the transaction"

	self addChange: (SoilCodeChange new
		 block: aChangeBlock;
		 yourself)
]

{ #category : 'writing' }
SoilSourceStore >> write: aChangeBlock version: aVersion pointing: aPointBlock [
	"aChangeBlock gets the model and the transaction, and adds aVersion. aPointBlock gets the index of aVersion: a provisional one now, the final one after the commit"

	self addChange: (SoilCodeChange new
		 block: aChangeBlock;
		 version: aVersion;
		 pointBlock: aPointBlock;
		 yourself)
]

{ #category : 'accessing' }
SoilSourceStore >> writer [
	"Answer my SoilCodeWriter, or nil if none is running"

	^ supervisor ifNotNil: [ supervisor residentNamed: #codeWriter ]
]
