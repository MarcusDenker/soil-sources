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

{ #category : 'accessing' }
SoilSourcesManager class >> defaultWindow [
	"How long a change may wait to be written, see SoilSourceStore>>#window:"

	^ 30 seconds
]

{ #category : 'installation' }
SoilSourcesManager class >> install [
	"Make a Soil sources manager current. The current manager stays as fallback for the sources that are not in Soil"

	^ self installOnPath: nil
]

{ #category : 'installation' }
SoilSourcesManager class >> installOnPath: aPathOrNil [
	"Make a Soil sources manager on the database at aPathOrNil current (nil means next to the image). The current manager stays as fallback for the sources that are not in Soil"

	| manager |
	self isInstalled ifTrue: [ ^ self current ].
	manager := self new
		           fallback: self current;
		           databasePath: aPathOrNil;
		           openStore;
		           yourself.
	manager store window: self defaultWindow.
	self current: manager.
	manager subscribe.
	SessionManager default registerUserClassNamed: self name.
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

{ #category : 'system startup' }
SoilSourcesManager class >> shutDown: isImageClosing [
	"I am registered in addition to SourcesManager, which only acts when the image closes: an image must not be saved with changes waiting"

	self isInstalled ifFalse: [ ^ self ].
	self current
		followImageName;
		ensureFlushing
]

{ #category : 'system startup' }
SoilSourcesManager class >> startUp: isImageStarting [
	"Nothing to do, SourcesManager starts the current manager"

	
]

{ #category : 'installation' }
SoilSourcesManager class >> uninstall [
	"Write the sources held in Soil back through the fallback manager and make it current again. The database is kept"

	| manager |
	self isInstalled ifFalse: [ ^ self ].
	manager := self current.
	manager unsubscribe.
	SessionManager default unregisterClassNamed: self name.
	manager store window: nil.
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

{ #category : 'private' }
SoilSourcesManager >> changeMethod: aMethod using: aBlock [
	"aBlock gets the SoilCodeMethod and the model"

	| className isMeta selector |
	className := aMethod methodClass instanceSide originalName.
	isMeta := aMethod methodClass isMeta.
	selector := aMethod selector.
	self writeChange: [ :model :transaction |
		model
			changeMethod: selector
			isMeta: isMeta
			inClassNamed: className
			in: transaction
			using: [ :codeMethod | aBlock value: codeMethod value: model ] ]
]

{ #category : 'versions' }
SoilSourcesManager >> changeRecordsFor: aMethod [
	"Answer the versions of aMethod, newest first, as the version browser wants them: the ones in Soil, then the ones the fallback finds in its files"

	| records pointer className isMeta |
	self ensureFlushing.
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

{ #category : 'announcements' }
SoilSourcesManager >> classAdded: anAnnouncement [

	self writePackageOf: anAnnouncement classAdded
]

{ #category : 'announcements' }
SoilSourcesManager >> classRepackaged: anAnnouncement [

	self writePackageOf: anAnnouncement classRepackaged
]

{ #category : 'system startup' }
SoilSourcesManager >> closeStore [

	store ifNotNil: [ self logFailuresOf: [ store close ] ]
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

	self logFailuresOf: [ store flush ]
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
SoilSourcesManager >> followImageName [
	"Go on with the copy of the database after a save as"

	self databasePath = store path ifTrue: [ ^ self ].
	self
		closeStore;
		openStore
]

{ #category : 'copying' }
SoilSourcesManager >> imageMovedWithNewName: newNameWithoutSuffix [
	"Copy the database next to the new image, as the fallback copies the changes file. This is sent for a save as and for a backup, before the image has its new name. After a backup the old image goes on, so changing to the copy is left to #followImageName"

	| newPath |
	fallback imageMovedWithNewName: newNameWithoutSuffix.
	databasePath ifNotNil: [ ^ self ].
	newPath := self defaultDatabasePathFor: (Smalltalk fullNameForImageNamed: newNameWithoutSuffix).
	newPath = store path ifTrue: [ ^ self ].
	self closeStore.
	[
		newPath ensureDeleteAll.
		store path copyAllTo: newPath ] ensure: [ store open ]
]

{ #category : 'import' }
SoilSourcesManager >> importAll [
	"Copy into Soil the packages and classes, and the sources of all methods and class comments that are still in the files of the fallback, and point to the copies. The history from before stays reachable as long as the files are there"

	self
		importPackages;
		importClasses;
		importMethods;
		importTraitCopies
]

{ #category : 'import' }
SoilSourcesManager >> importClasses [

	self inBatchesOver: self class environment allClassesAndTraits do: [ :class |
		| pointer |
		self writePackageOf: class.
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
			of: aMethod.
		aMethod isExtension ifTrue: [ self writePackageOfMethod: aMethod ] ]
]

{ #category : 'import' }
SoilSourcesManager >> importMethods [

	self inBatchesOver: (self legacyMethodsSelect: [ :method | method isFromTrait not ]) do: [ :method | self importMethod: method ]
]

{ #category : 'import' }
SoilSourcesManager >> importPackages [

	self inBatchesOver: PackageOrganizer default packages do: [ :package |
		| name |
		name := package name.
		self writeChange: [ :model :transaction | model ensurePackageNamed: name ] ]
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

{ #category : 'private' }
SoilSourcesManager >> logFailuresOf: aBlock [
	"The change is not lost: the store keeps it and tries again"

	^ aBlock
		  on: Error
		  do: [ :error | self logFailure: error ]
]

{ #category : 'announcements' }
SoilSourcesManager >> methodAdded: anAnnouncement [

	anAnnouncement methodAffected isExtension ifTrue: [ self writePackageOfMethod: anAnnouncement methodAffected ]
]

{ #category : 'announcements' }
SoilSourcesManager >> methodRecategorized: anAnnouncement [

	| method protocol |
	method := anAnnouncement methodAffected.
	method isFromTrait ifTrue: [ ^ self ].
	protocol := method protocolName.
	self changeMethod: method using: [ :codeMethod :model | codeMethod protocol: protocol ]
]

{ #category : 'announcements' }
SoilSourcesManager >> methodRepackaged: anAnnouncement [

	self writePackageOfMethod: anAnnouncement methodAffected
]

{ #category : 'system startup' }
SoilSourcesManager >> openStore [

	store := store ifNil: [ SoilSourceStore new ].
	store path: self databasePath.
	store open
]

{ #category : 'announcements' }
SoilSourcesManager >> packageAdded: anAnnouncement [

	| name |
	name := anAnnouncement package name.
	self writeChange: [ :model :transaction | model ensurePackageNamed: name ]
]

{ #category : 'announcements' }
SoilSourcesManager >> packageRemoved: anAnnouncement [

	| name |
	name := anAnnouncement package name.
	self writeChange: [ :model :transaction | model removePackageNamed: name ]
]

{ #category : 'announcements' }
SoilSourcesManager >> packageRenamed: anAnnouncement [

	| oldName newName |
	oldName := anAnnouncement oldName.
	newName := anAnnouncement newName.
	self writeChange: [ :model :transaction | model renamePackageNamed: oldName to: newName in: transaction ].
	anAnnouncement package definedClasses do: [ :class | self writeClassCreation: class ]
]

{ #category : 'announcements' }
SoilSourcesManager >> packageTagRenamed: anAnnouncement [

	anAnnouncement tag classes do: [ :class | self writePackageOf: class ]
]

{ #category : 'private - pointers' }
SoilSourcesManager >> point: aMethod to: aSourcePointer [
	"A method doing an FFI call is replaced by a generated one when it first runs, and put back when the image starts. So the original has to get the pointer, too.
	While the pointer is provisional the method keeps its source as a property. It is removed last, so there is no moment without a source"

	| isFinal |
	isFinal := (self isSoilPointer: aSourcePointer) not or: [ (store isProvisional: (self indexFromPointer: aSourcePointer)) not ].
	{
		aMethod.
		(aMethod propertyAt: #ffiNonCompiledMethod) } do: [ :method |
			method ifNotNil: [
				method setSourcePointer: aSourcePointer.
				isFinal ifTrue: [ method removeProperty: #source ] ] ]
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
	store path: self databasePath.
	store reopen
]

{ #category : 'accessing' }
SoilSourcesManager >> store [

	^ store
]

{ #category : 'announcements' }
SoilSourcesManager >> subscribe [
	"SourcesManager is not told about packages, and not when a method moves to another protocol"

	self class codeChangeAnnouncer weak
		when: ClassAdded send: #classAdded: to: self;
		when: ClassRepackaged send: #classRepackaged: to: self;
		when: MethodAdded send: #methodAdded: to: self;
		when: MethodRepackaged send: #methodRepackaged: to: self;
		when: MethodRecategorized send: #methodRecategorized: to: self;
		when: PackageAdded send: #packageAdded: to: self;
		when: PackageRemoved send: #packageRemoved: to: self;
		when: PackageRenamed send: #packageRenamed: to: self;
		when: PackageTagRenamed send: #packageTagRenamed: to: self
]

{ #category : 'accessing' }
SoilSourcesManager >> timeStampAt: aSourcePointer [

	(self isSoilPointer: aSourcePointer) ifFalse: [ ^ fallback timeStampAt: aSourcePointer ].
	^ (self versionAt: aSourcePointer) ifNil: [ '' ] ifNotNil: [ :version | version timestamp ifNil: [ '' ] ]
]

{ #category : 'announcements' }
SoilSourcesManager >> unsubscribe [

	self class codeChangeAnnouncer unsubscribe: self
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

{ #category : 'private' }
SoilSourcesManager >> writeChange: aBlock [

	self logFailuresOf: [ store write: aBlock ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassCreation: aClass [

	| className definition |
	className := aClass instanceSide originalName.
	definition := aClass instanceSide definitionString.
	self writeChange: [ :model :transaction | model defineClassNamed: className as: definition in: transaction ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassRemoved: aClass [
	"The class is obsolete by now, its name starts with AnObsolete"

	| className |
	className := aClass instanceSide originalName.
	self writeChange: [ :model :transaction | model removeClassNamed: className ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassRenamed: aClass oldName: aString [

	| newName definition |
	newName := aClass instanceSide name.
	definition := aClass instanceSide definitionString.
	self writeChange: [ :model :transaction |
		model
			renameClassNamed: aString to: newName in: transaction;
			defineClassNamed: newName as: definition in: transaction ]
]

{ #category : 'writing' }
SoilSourcesManager >> writeComment: aString stamp: aStamp of: aClass [

	self logFailuresOf: [
		self
			writeCommentVersion: (self
				 versionOf: aString
				 timestamp: aStamp
				 protocol: nil
				 legacyPrior: aClass commentSourcePointer)
			of: aClass ]
]

{ #category : 'private' }
SoilSourcesManager >> writeCommentVersion: aVersion of: aClass [

	| className |
	className := aClass instanceSide originalName.
	store
		write: [ :model :transaction | model addCommentVersion: aVersion toClassNamed: className in: transaction ]
		version: aVersion
		pointing: [ :index | aClass commentSourcePointer: (self pointerForIndex: index) ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeMethodRemoved: aMethod from: aBehavior [

	| className isMeta selector |
	className := aBehavior instanceSide originalName.
	isMeta := aBehavior isMeta.
	selector := aMethod selector.
	self writeChange: [ :model :transaction |
		model
			removeMethod: selector
			isMeta: isMeta
			fromClassNamed: className
			in: transaction ]
]

{ #category : 'private' }
SoilSourcesManager >> writePackageOf: aClass [
	"The definition string names the package, too. At #writeClassCreation: a new class is not in its package yet"

	| className packageName tagName |
	self writeClassCreation: aClass.
	className := aClass instanceSide originalName.
	packageName := (aClass instanceSide package ifNil: [ ^ self ]) name.
	tagName := aClass instanceSide packageTag name.
	self writeChange: [ :model :transaction |
		model
			putClassNamed: className
			inPackageNamed: packageName
			tag: tagName
			in: transaction ]
]

{ #category : 'private' }
SoilSourcesManager >> writePackageOfMethod: aMethod [

	| packageName |
	aMethod isFromTrait ifTrue: [ ^ self ].
	packageName := aMethod isExtension ifTrue: [ aMethod package name ].
	self
		changeMethod: aMethod
		using: [ :codeMethod :model | codeMethod extensionPackage: (packageName ifNotNil: [ model ensurePackageNamed: packageName ]) ]
]

{ #category : 'writing' }
SoilSourcesManager >> writeSource: source of: aMethod withFooter: footer protocol: protocol timestamp: aTimestamp priorSourcePointer: priorSourcePointer [

	aMethod propertyAt: #source put: source.
	self logFailuresOf: [
		self
			writeVersion: (self
				 versionOf: source
				 timestamp: aTimestamp
				 protocol: protocol
				 legacyPrior: priorSourcePointer)
			of: aMethod.
		"The copies of a trait method in the users of the trait take over its pointer, so it has to be final"
		aMethod methodClass isTrait ifTrue: [ store flush ] ]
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
		version: aVersion
		pointing: [ :index | self point: aMethod to: (self pointerForIndex: index) ]
]
