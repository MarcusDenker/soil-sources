"
I am a sources manager that keeps the source code of the image in a Soil database instead of the .sources and .changes files.

A source pointer I hand out has bit 39 set (see #pointerTag); the rest is the index of the Soil object id of a SoilCodeVersion, so reading a source needs no lookup. Any other pointer is a legacy pointer into the .sources or .changes file, and I forward it to fallback, the FilesSourcesManager that was current when I was installed. This lets me take over a running image without converting it.

	SoilSourcesManager install.            ""new code goes to Soil from now on""
	SoilSourcesManager current importAll.  ""optional: move all existing sources to Soil too""
	SoilSourcesManager uninstall.          ""write Soil sources back to .changes and restore the file manager""

The database lives next to the image, in a directory named after the image with the suffix .soil.
"
Class {
	#name : 'SoilSourcesManager',
	#superclass : 'SourcesManager',
	#instVars : [
		'store',
		'fallback',
		'databasePath'
	],
	#category : 'Soil-Sources-Core',
	#package : 'Soil-Sources',
	#tag : 'Core'
}

{ #category : 'installation' }
SoilSourcesManager class >> install [
	"Make a Soil sources manager current. The current manager stays as fallback for the sources that are not in Soil"

	^ self installOnPath: nil
]

{ #category : 'installation' }
SoilSourcesManager class >> installOnPath: aPathOrNil [
	"Make a Soil sources manager on the database at aPathOrNil current (nil means next to the image). The current manager stays as fallback for the sources that are not in Soil"

	| manager |
	(self current isKindOf: self) ifTrue: [ ^ self current ].
	manager := self new
		           fallback: self current;
		           databasePath: aPathOrNil;
		           openStore;
		           yourself.
	self current: manager.
	^ manager
]

{ #category : 'testing' }
SoilSourcesManager class >> isInstalled [

	^ self current isKindOf: self
]

{ #category : 'accessing' }
SoilSourcesManager class >> pointerTag [
	"Source pointers with this bit set are ids in the Soil store. The trailer of a CompiledMethod holds 5 bytes, and the file pointers of FilesSourcesManager stay far below this bit"

	^ 1 << 39
]

{ #category : 'installation' }
SoilSourcesManager class >> uninstall [
	"Write the sources held in Soil back through the fallback manager and make it current again. The database is kept"

	| manager |
	manager := self current.
	(manager isKindOf: self) ifFalse: [ ^ self ].
	manager writeBackToFallback.
	self current: manager fallback.
	manager closeStore
]

{ #category : 'private' }
SoilSourcesManager >> allCommentedClassesDo: aBlock [

	Smalltalk allClassesAndTraitsDo: [ :each | each commentSourcePointer ifNotNil: [ aBlock value: each ] ]
]

{ #category : 'private' }
SoilSourcesManager >> allMethodsDo: aBlock [

	SystemNavigation default allBehaviorsDo: [ :behavior | behavior methodsDo: aBlock ]
]

{ #category : 'versions' }
SoilSourcesManager >> changeRecordsFor: aMethod [
	"Answer the versions of aMethod, newest first, as the version browser wants them: the ones in Soil, then the ones the fallback finds in its files"

	| records pointer className isMeta |
	pointer := aMethod sourcePointer.
	className := aMethod methodClass instanceSide name.
	isMeta := aMethod methodClass isMeta.
	records := OrderedCollection new.
	(self isSoilPointer: pointer) ifTrue: [
		store versionsFrom: (self indexFromPointer: pointer) do: [ :version |
			records add: ((RGMethodDefinition named: aMethod selector)
				 parentName: aMethod methodClass name;
				 isMeta: isMeta;
				 sourceCode: version source;
				 protocol: version protocol;
				 stamp: version timestamp;
				 yourself).
			pointer := version legacyPrior ] ].
	((self isLegacyPointer: pointer) and: [ fallback respondsTo: #changeRecordsFrom:className:isMeta: ]) ifTrue: [
		records addAll: (fallback changeRecordsFrom: pointer className: className isMeta: isMeta) ].
	^ records
]

{ #category : 'system startup' }
SoilSourcesManager >> closeStore [

	store ifNotNil: [ store close ]
]

{ #category : 'accessing' }
SoilSourcesManager >> commentTimeStampAt: aSourcePointer [

	^ (self isSoilPointer: aSourcePointer)
		  ifTrue: [ self timeStampAt: aSourcePointer ]
		  ifFalse: [ fallback commentTimeStampAt: aSourcePointer ]
]

{ #category : 'accessing' }
SoilSourcesManager >> databasePath [

	^ databasePath ifNil: [ self defaultDatabasePathFor: Smalltalk imageFile fullName ]
]

{ #category : 'accessing' }
SoilSourcesManager >> databasePath: aPathOrNil [
	"Use the database at aPathOrNil. nil means the default, next to the image"

	databasePath := aPathOrNil ifNotNil: [ :path | path asFileReference ]
]

{ #category : 'private' }
SoilSourcesManager >> defaultDatabasePathFor: anImageName [

	| image |
	image := anImageName asFileReference.
	^ image parent / (image basenameWithoutExtension: 'image') , 'soil'
]

{ #category : 'writing' }
SoilSourcesManager >> deferFlushDuring: aBlock [
	"Write the sources of aBlock in one Soil transaction. Monticello loads go through here"

	store beginBatch.
	^ aBlock ensure: [
		  [ store endBatch ]
			  on: Error
			  do: [ :error | self logFailure: error ] ]
]

{ #category : 'writing' }
SoilSourcesManager >> ensureFlushing [

	store flush
]

{ #category : 'accessing' }
SoilSourcesManager >> fallback [

	^ fallback
]

{ #category : 'accessing' }
SoilSourcesManager >> fallback: aSourcesManager [

	fallback := aSourcesManager
]

{ #category : 'copying' }
SoilSourcesManager >> imageMovedWithNewName: newNameWithoutSuffix [
	"Save as: copy the database next to the new image, as the fallback copies the changes file"

	| newPath |
	fallback imageMovedWithNewName: newNameWithoutSuffix.
	databasePath ifNotNil: [ ^ self ].
	newPath := self defaultDatabasePathFor: newNameWithoutSuffix , '.image'.
	newPath = store path ifTrue: [ ^ self ].
	self closeStore.
	newPath ensureDeleteAll.
	store path copyAllTo: newPath.
	self openStore
]

{ #category : 'import' }
SoilSourcesManager >> importAll [
	"Copy into Soil the classes, and the sources of all methods and class comments that are still in the files of the fallback, and point to the copies. The history from before stays reachable as long as the files are there"

	self
		importClasses;
		importMethods;
		importTraitCopies
]

{ #category : 'import' }
SoilSourcesManager >> importClasses [

	self inBatchesOver: Smalltalk allClassesAndTraits do: [ :class |
		| pointer |
		self writeClassCreation: class.
		pointer := class commentSourcePointer.
		(self isLegacyPointer: pointer) ifTrue: [
			(fallback sourceCodeAt: pointer) ifNotNil: [ :comment |
				self
					writeCommentVersion: (self
						 versionOf: comment
						 timestamp: (fallback commentTimeStampAt: pointer)
						 protocol: nil
						 legacyPrior: pointer)
					of: class ] ] ]
]

{ #category : 'private' }
SoilSourcesManager >> importMethod: aMethod [

	| pointer |
	pointer := aMethod sourcePointer.
	(fallback sourceCodeAt: pointer) ifNotNil: [ :source |
		self
			writeVersion: (self
				 versionOf: source
				 timestamp: (fallback timeStampAt: pointer)
				 protocol: aMethod protocolName
				 legacyPrior: pointer)
			of: aMethod ]
]

{ #category : 'import' }
SoilSourcesManager >> importMethods [

	self inBatchesOver: (self legacyMethodsSelect: [ :method | method isFromTrait not ]) do: [ :method | self importMethod: method ]
]

{ #category : 'import' }
SoilSourcesManager >> importTraitCopies [
	"The copies of a trait method in the users of the trait share its version. A copy with a source of its own, as an alias has, is imported as a method of the user"

	self inBatchesOver: (self legacyMethodsSelect: [ :method | method isFromTrait ]) do: [ :method |
		| original |
		original := method origin compiledMethodAt: method selector ifAbsent: [ nil ].
		(original isNotNil and: [
			 (self isSoilPointer: original sourcePointer) and: [
				 (self sourceCodeAt: original sourcePointer) = (fallback sourceCodeAt: method sourcePointer) ] ])
			ifTrue: [ self point: method to: original sourcePointer ]
			ifFalse: [ self importMethod: method ] ]
]

{ #category : 'private' }
SoilSourcesManager >> inBatchesOver: aCollection do: aBlock [

	| stream |
	stream := aCollection asOrderedCollection readStream.
	[ stream atEnd ] whileFalse: [ store batchDuring: [ (stream next: 5000) do: aBlock ] ]
]

{ #category : 'private - pointers' }
SoilSourcesManager >> indexFromPointer: aSourcePointer [

	^ aSourcePointer - self class pointerTag
]

{ #category : 'private - pointers' }
SoilSourcesManager >> isLegacyPointer: aSourcePointer [
	"Answer whether aSourcePointer points into the fallback's files"

	^ aSourcePointer isNotNil and: [ aSourcePointer > 0 and: [ (self isSoilPointer: aSourcePointer) not ] ]
]

{ #category : 'private - pointers' }
SoilSourcesManager >> isSoilPointer: aSourcePointer [

	^ aSourcePointer isNotNil and: [ aSourcePointer >= self class pointerTag ]
]

{ #category : 'private' }
SoilSourcesManager >> legacyMethodsSelect: aBlock [

	| methods |
	methods := OrderedCollection new.
	self allMethodsDo: [ :method |
		((self isLegacyPointer: method sourcePointer) and: [ aBlock value: method ]) ifTrue: [ methods add: method ] ].
	^ methods
]

{ #category : 'private' }
SoilSourcesManager >> legacyPriorOf: aSourcePointer [
	"Answer the pointer into the files the history at aSourcePointer goes back to, or 0"

	| pointer |
	store versionsFrom: (self indexFromPointer: aSourcePointer) do: [ :version | pointer := version legacyPrior ].
	^ pointer ifNil: [ 0 ]
]

{ #category : 'private' }
SoilSourcesManager >> logFailure: anError [

	Transcript newLineShow: 'SoilSourcesManager: ' , anError description
]

{ #category : 'system startup' }
SoilSourcesManager >> openStore [

	store := SoilSourceStore onPath: self databasePath.
	store open
]

{ #category : 'private - pointers' }
SoilSourcesManager >> point: aMethod to: aSourcePointer [
	"A method doing an FFI call is replaced by a generated one when it first runs, and put back when the image starts. So the original has to get the pointer, too"

	aMethod sourcePointer: aSourcePointer.
	aMethod propertyAt: #ffiNonCompiledMethod ifPresent: [ :original | original sourcePointer: aSourcePointer ]
]

{ #category : 'private - pointers' }
SoilSourcesManager >> pointerForIndex: anIndex [

	^ self class pointerTag + anIndex
]

{ #category : 'accessing' }
SoilSourcesManager >> protocolAt: aSourcePointer [

	| protocol |
	(self isSoilPointer: aSourcePointer) ifFalse: [ ^ fallback protocolAt: aSourcePointer ].
	protocol := (self versionAt: aSourcePointer) ifNotNil: [ :version | version protocol ].
	^ protocol ifNil: [ 'unfound protocol' ]
]

{ #category : 'querying' }
SoilSourcesManager >> reportString [

	^ String streamContents: [ :stream |
		  stream
			  nextPutAll: 'Soil sources: ';
			  nextPutAll: store path fullName;
			  cr;
			  nextPutAll: 'Fallback: ';
			  nextPutAll: fallback reportString ]
]

{ #category : 'initialization' }
SoilSourcesManager >> reset [

	fallback reset
]

{ #category : 'system startup' }
SoilSourcesManager >> shutDown [

	self closeStore.
	fallback shutDown
]

{ #category : 'accessing' }
SoilSourcesManager >> sourceCodeAt: aSourcePointer [

	(self isSoilPointer: aSourcePointer) ifFalse: [ ^ fallback sourceCodeAt: aSourcePointer ].
	^ (self versionAt: aSourcePointer) ifNotNil: [ :version | version source ]
]

{ #category : 'system startup' }
SoilSourcesManager >> startUp [
	"The image was started: the Soil instance saved in it is stale, so open the database again"

	fallback startUp.
	self openStore
]

{ #category : 'accessing' }
SoilSourcesManager >> store [

	^ store
]

{ #category : 'accessing' }
SoilSourcesManager >> timeStampAt: aSourcePointer [

	(self isSoilPointer: aSourcePointer) ifFalse: [ ^ fallback timeStampAt: aSourcePointer ].
	^ (self versionAt: aSourcePointer) ifNil: [ '' ] ifNotNil: [ :version | version timestamp ifNil: [ '' ] ]
]

{ #category : 'accessing' }
SoilSourcesManager >> versionAt: aSourcePointer [
	"Answer the SoilCodeVersion aSourcePointer points to, or nil"

	^ store versionAt: (self indexFromPointer: aSourcePointer)
]

{ #category : 'private' }
SoilSourcesManager >> versionOf: aString timestamp: aTimestamp protocol: aProtocol legacyPrior: aSourcePointer [

	^ SoilCodeVersion new
		  source: aString asString;
		  timestamp: aTimestamp;
		  protocol: aProtocol;
		  legacyPrior: ((self isLegacyPointer: aSourcePointer) ifTrue: [ aSourcePointer ]);
		  yourself
]

{ #category : 'private' }
SoilSourcesManager >> writeBackCommentOf: aClass [

	| pointer |
	pointer := aClass commentSourcePointer.
	(self versionAt: pointer) ifNotNil: [ :version |
		aClass commentSourcePointer: (self legacyPriorOf: pointer).
		fallback writeComment: version source stamp: version timestamp of: aClass ]
]

{ #category : 'private' }
SoilSourcesManager >> writeBackMethod: aMethod [

	| pointer |
	pointer := aMethod sourcePointer.
	(self versionAt: pointer) ifNotNil: [ :version |
		fallback
			writeSource: version source
			of: aMethod
			withFooter: ''
			protocol: version protocol
			timestamp: version timestamp
			priorSourcePointer: (self legacyPriorOf: pointer) ]
]

{ #category : 'import' }
SoilSourcesManager >> writeBackToFallback [
	"Write every source and comment the image takes from Soil through the fallback manager, and point to the copies. Used by uninstall"

	fallback deferFlushDuring: [
		| written |
		written := Dictionary new.
		self allMethodsDo: [ :method |
			| pointer |
			pointer := method sourcePointer.
			(self isSoilPointer: pointer) ifTrue: [
				written at: pointer ifAbsentPut: [
					self writeBackMethod: method.
					method sourcePointer ].
				self point: method to: (written at: pointer) ] ].
		self allCommentedClassesDo: [ :class |
			(self isSoilPointer: class commentSourcePointer) ifTrue: [ self writeBackCommentOf: class ] ] ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassCreation: aClass [

	| className definition |
	className := aClass instanceSide originalName.
	definition := aClass instanceSide definitionString.
	store write: [ :model :transaction |
		model defineClassNamed: className as: definition in: transaction.
		nil ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassRemoved: aClass [
	"The class is obsolete by now, its name starts with AnObsolete"

	| className |
	className := aClass instanceSide originalName.
	store write: [ :model :transaction |
		model removeClassNamed: className.
		nil ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassRenamed: aClass oldName: aString [

	| newName definition |
	newName := aClass instanceSide name.
	definition := aClass instanceSide definitionString.
	store write: [ :model :transaction |
		model
			renameClassNamed: aString to: newName in: transaction;
			defineClassNamed: newName as: definition in: transaction.
		nil ]
]

{ #category : 'writing' }
SoilSourcesManager >> writeComment: aString stamp: aStamp of: aClass [
	"A class has no place to keep a comment that is not written yet, so this does not wait for the end of a batch"

	self
		writeCommentVersion: (self
			 versionOf: aString
			 timestamp: aStamp
			 protocol: nil
			 legacyPrior: aClass commentSourcePointer)
		of: aClass.
	store flush
]

{ #category : 'private' }
SoilSourcesManager >> writeCommentVersion: aVersion of: aClass [

	| className |
	className := aClass instanceSide originalName.
	store
		write: [ :model :transaction | model addCommentVersion: aVersion toClassNamed: className in: transaction ]
		whenCommitted: [ :index | aClass commentSourcePointer: (self pointerForIndex: index) ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeMethodRemoved: aMethod from: aBehavior [

	| className isMeta selector |
	className := aBehavior instanceSide originalName.
	isMeta := aBehavior isMeta.
	selector := aMethod selector.
	store write: [ :model :transaction |
		model
			removeMethod: selector
			isMeta: isMeta
			fromClassNamed: className
			in: transaction.
		nil ]
]

{ #category : 'writing' }
SoilSourcesManager >> writeSource: source of: aMethod withFooter: footer protocol: protocol timestamp: aTimestamp priorSourcePointer: priorSourcePointer [
	"The method keeps its source as a property until the version is committed, as only then there is a pointer to it. If the commit fails it just keeps it"

	aMethod propertyAt: #source put: source.
	[
		self
			writeVersion: (self
				 versionOf: source
				 timestamp: aTimestamp
				 protocol: protocol
				 legacyPrior: priorSourcePointer)
			of: aMethod.
		"The copies of a trait method in the users of the trait take over its pointer, so it can not wait for the end of a batch"
		aMethod methodClass isTrait ifTrue: [ store flush ] ]
		on: Error
		do: [ :error | self logFailure: error ]
]

{ #category : 'private' }
SoilSourcesManager >> writeVersion: aVersion of: aMethod [

	| className isMeta selector |
	className := aMethod methodClass instanceSide originalName.
	isMeta := aMethod methodClass isMeta.
	selector := aMethod selector.
	store
		write: [ :model :transaction |
			model
				addVersion: aVersion
				toMethod: selector
				isMeta: isMeta
				inClassNamed: className
				in: transaction ]
		whenCommitted: [ :index | self point: aMethod to: (self pointerForIndex: index) ]
]
