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
SoilSourcesManagerTest >> assertClass: aClassName isIn: aPackageName tag: aTagName [

	manager store readModelDo: [ :model |
		| class |
		class := model classNamed: aClassName.
		self assert: class package name equals: aPackageName.
		self assert: class tag equals: aTagName.
		self assert: (class definition includesSubstring: aPackageName) ]
]

{ #category : 'helpers' }
SoilSourcesManagerTest >> assertModelHas: aClassName [

	manager store readModelDo: [ :model | self assert: ((model classNamed: aClassName) definition includesSubstring: aClassName) ]
]

{ #category : 'helpers' }
SoilSourcesManagerTest >> codeMethod: aSelector do: aBlock [

	manager store readModelDo: [ :model |
		aBlock value: (model methodNamed: aSelector isMeta: false inClassNamed: #SoilSourcesTestTarget) ]
]

{ #category : 'helpers' }
SoilSourcesManagerTest >> compile: aString [

	^ self whileCurrentDo: [ SoilSourcesTestTarget >> (SoilSourcesTestTarget compile: aString classified: 'test') ]
]

{ #category : 'helpers' }
SoilSourcesManagerTest >> denyModelHas: aClassName [

	manager store readModelDo: [ :model | self assert: (model classNamed: aClassName) isNil ]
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
	{
		SoilSourcesTestTarget.
		SoilSourcesTestTarget class.
		TSoilSourcesTestTrait } do: [ :each | each selectors do: [ :selector | each removeSelectorSilently: selector ] ].
	manager closeStore.
	path ensureDeleteAll.
	super tearDown
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testBatchedCompilation [

	| methods |
	self whileCurrentDo: [
		manager deferFlushDuring: [
			methods := (1 to: 10) collect: [ :i |
				           SoilSourcesTestTarget >> (SoilSourcesTestTarget compile: ('m{1} ^ {1}' format: { i }) classified: 'test') ].
			self assert: methods last sourceCode equals: 'm10 ^ 10' ] ].
	manager
		closeStore;
		openStore.
	methods withIndexDo: [ :method :i |
		self deny: (method hasProperty: #source).
		self assert: (manager sourceCodeAt: method sourcePointer) equals: ('m{1} ^ {1}' format: { i }) ]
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
SoilSourcesManagerTest >> testClassLifeCycle [

	| class |
	[
		self whileCurrentDo: [
			class := Object << #SoilSourcesTemporaryClass package: 'Soil-Sources-Tests'.
			class := class install.
			class compile: 'answer ^ 42' classified: 'test'.
			self assertModelHas: #SoilSourcesTemporaryClass.
			class rename: #SoilSourcesRenamedClass.
			self assertModelHas: #SoilSourcesRenamedClass.
			self denyModelHas: #SoilSourcesTemporaryClass.
			manager store readModelDo: [ :model |
				self
					assert: (model methodNamed: #answer isMeta: false inClassNamed: #SoilSourcesRenamedClass) version source
					equals: 'answer ^ 42' ].
			class removeFromSystem.
			self denyModelHas: #SoilSourcesRenamedClass ] ] ensure: [ class isObsolete ifFalse: [ class removeFromSystem ] ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testCompiledMethodGoesToSoil [

	| method version |
	method := self compile: 'answer ^ 42'.
	self assert: (manager isSoilPointer: method sourcePointer).
	self deny: (method hasProperty: #source).
	version := manager versionAt: method sourcePointer.
	self assert: version source equals: 'answer ^ 42'.
	self assert: version protocol equals: 'test'.
	self whileCurrentDo: [
		self assert: method sourceCode equals: 'answer ^ 42'.
		self assert: method timeStamp equals: version timestamp.
		self deny: method timeStamp isEmpty ].
	manager store readModelDo: [ :model |
		self
			assert: (model methodNamed: #answer isMeta: false inClassNamed: #SoilSourcesTestTarget) version source
			equals: 'answer ^ 42' ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testDelayedClassComment [

	| pointer |
	EpMonitor current isEnabled ifFalse: [ ^ self skip ].
	pointer := SoilSourcesTestTarget commentSourcePointer.
	manager store window: 1 hour.
	[
		self whileCurrentDo: [
			SoilSourcesTestTarget comment: 'A new comment' stamp: 'a stamp'.
			self assert: manager store hasPendingChanges.
			self assert: SoilSourcesTestTarget comment equals: 'A new comment'.
			manager ensureFlushing.
			self assert: SoilSourcesTestTarget comment equals: 'A new comment'.
			self assert: SoilSourcesTestTarget commentStamp equals: 'a stamp' ] ] ensure: [
		SoilSourcesTestTarget commentSourcePointer: pointer ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testDelayedWrite [

	| method |
	EpMonitor current isEnabled ifFalse: [ ^ self skip ].
	manager store window: 1 hour.
	method := self compile: 'answer ^ 42'.
	self assert: manager store hasPendingChanges.
	self whileCurrentDo: [
		self assert: method sourceCode equals: 'answer ^ 42'.
		self deny: method timeStamp isEmpty.
		"asking for the versions writes what is waiting"
		self assert: (manager changeRecordsFor: method) size equals: 1 ].
	self deny: manager store hasPendingChanges.
	self deny: (method hasProperty: #source).
	self assert: (manager sourceCodeAt: method sourcePointer) equals: 'answer ^ 42'
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testExtensionMethod [

	[
		self whileCurrentDo: [ SoilSourcesTestTarget compile: 'answer ^ 42' classified: '*TemporaryExtensions' ].
		self codeMethod: #answer do: [ :method | self assert: method extensionPackage name equals: #TemporaryExtensions ].
		self whileCurrentDo: [ SoilSourcesTestTarget classify: #answer under: 'test' ].
		self codeMethod: #answer do: [ :method | self assert: method extensionPackage isNil ] ] ensure: [
		PackageOrganizer default packages
			select: [ :each | each name = 'TemporaryExtensions' ]
			thenDo: [ :each | each removeFromSystem ] ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testFailedWriteKeepsSourceInMethod [

	| method |
	manager closeStore.
	[ method := self compile: 'answer ^ 42' ] ensure: [ manager openStore ].
	self assert: method sourceCode equals: 'answer ^ 42'.
	manager ensureFlushing.
	self deny: (method hasProperty: #source).
	self assert: (manager sourceCodeAt: method sourcePointer) equals: 'answer ^ 42'
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testImportPointsOriginalOfFFIMethod [

	| method original |
	SoilSourcesTestTarget compile: 'answer ^ 42' classified: 'test'.
	method := SoilSourcesTestTarget >> #answer.
	original := method copy.
	method propertyAt: #ffiNonCompiledMethod put: original.
	manager importMethod: method.
	self assert: (manager isSoilPointer: method sourcePointer).
	self assert: original sourcePointer equals: method sourcePointer
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testLegacySourcesGoToFallback [

	| method |
	method := Object >> #printString.
	self assert: (manager sourceCodeAt: method sourcePointer) equals: method sourceCode.
	self assert: (manager timeStampAt: method sourcePointer) equals: method timeStamp
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testMethodRemoval [

	self compile: 'answer ^ 42'.
	self whileCurrentDo: [ SoilSourcesTestTarget removeSelector: #answer ].
	manager store readModelDo: [ :model |
		self assert: (model methodNamed: #answer isMeta: false inClassNamed: #SoilSourcesTestTarget) isNil ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testPackageLifeCycle [

	| class package |
	[
		self whileCurrentDo: [
			class := ((Object << #SoilSourcesTemporaryClass)
				          tag: 'Some';
				          package: 'Soil-Sources-Temporary') install.
			package := class package.
			self assertClass: #SoilSourcesTemporaryClass isIn: 'Soil-Sources-Temporary' tag: 'Some'.
			package renameTo: 'Soil-Sources-Temporary2'.
			self assertClass: #SoilSourcesTemporaryClass isIn: 'Soil-Sources-Temporary2' tag: 'Some'.
			manager store readModelDo: [ :model | self assert: (model packageNamed: 'Soil-Sources-Temporary') isNil ].
			(package tagNamed: 'Some') renameTo: 'Other'.
			self assertClass: #SoilSourcesTemporaryClass isIn: 'Soil-Sources-Temporary2' tag: 'Other'.
			package removeFromSystem.
			self denyModelHas: #SoilSourcesTemporaryClass.
			manager store readModelDo: [ :model | self assert: (model packageNamed: 'Soil-Sources-Temporary2') isNil ] ] ] ensure: [
			PackageOrganizer default packages
				select: [ :each | each name beginsWith: 'Soil-Sources-Temporary' ]
				thenDo: [ :each | each removeFromSystem ] ]
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testPointersAreTagged [

	self deny: (manager isSoilPointer: (Object >> #printString) sourcePointer).
	self assert: (manager isSoilPointer: (manager pointerForIndex: 1)).
	self assert: (manager indexFromPointer: (manager pointerForIndex: 17)) equals: 17.
	self assert: (manager pointerForIndex: 1) < (1 << (CompiledMethod trailerSize * 8))
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testProtocolChange [

	self compile: 'answer ^ 42'.
	self whileCurrentDo: [ SoilSourcesTestTarget classify: #answer under: 'other' ].
	self codeMethod: #answer do: [ :method | self assert: method protocol equals: 'other' ]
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
SoilSourcesManagerTest >> testTraitMethodInBatch [

	| copy original |
	self whileCurrentDo: [
		manager deferFlushDuring: [ TSoilSourcesTestTrait compile: 'traitAnswer ^ 42' classified: 'test' ].
		original := TSoilSourcesTestTrait >> #traitAnswer.
		copy := SoilSourcesTestTraitUser >> #traitAnswer.
		self assert: original sourceCode equals: 'traitAnswer ^ 42'.
		self assert: copy sourceCode equals: 'traitAnswer ^ 42' ].
	self assert: copy sourcePointer equals: original sourcePointer
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testVersionsAreChained [

	| method versions |
	self compile: 'answer ^ 1'.
	method := self compile: 'answer ^ 2'.
	versions := manager changeRecordsFor: method.
	self assert: (versions collect: [ :each | each asRingDefinition sourceCode ] as: Array) equals: #( 'answer ^ 2' 'answer ^ 1' )
]

{ #category : 'tests' }
SoilSourcesManagerTest >> testVersionsContinueInFiles [

	| versions method |
	SoilSourcesTestTarget compile: 'answer ^ 1' classified: 'test'.
	method := self compile: 'answer ^ 2'.
	versions := manager changeRecordsFor: method.
	self assert: (versions collect: [ :each | each asRingDefinition sourceCode ] as: Array) equals: #( 'answer ^ 2' 'answer ^ 1' )
]

{ #category : 'helpers' }
SoilSourcesManagerTest >> whileCurrentDo: aBlock [

	SourcesManager current: manager.
	manager subscribe.
	^ aBlock ensure: [
		  manager unsubscribe.
		  SourcesManager current: previous ]
]
