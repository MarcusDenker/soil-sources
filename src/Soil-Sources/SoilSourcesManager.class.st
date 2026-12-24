"
I am a sources manager that keeps the source code of the image in a Soil database instead of the .sources and .changes files.

A source pointer I hand out has bit 39 set (see #pointerTag); the rest is the id of a SoilSourceEntry in my store. Any other pointer is a legacy pointer into the .sources or .changes file, and I forward it to fallback, the FilesSourcesManager that was current when I was installed. This lets me take over a running image without converting it.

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

{ #category : 'private' }
SoilSourcesManager >> at: aSourcePointer soil: soilBlock legacy: legacyBlock [
	"Evaluate soilBlock with the entry if aSourcePointer is in Soil (answering nil if the entry is missing), else legacyBlock"

	^ (self isSoilPointer: aSourcePointer)
		  ifTrue: [ (self entryAt: aSourcePointer) ifNotNil: [ :entry | soilBlock value: entry ] ]
		  ifFalse: [ legacyBlock value ]
]

{ #category : 'versions' }
SoilSourcesManager >> changeRecordsFor: aMethod [
	"Answer the versions of aMethod, newest first, for the version browser"

	^ self versionsFrom: aMethod sourcePointer className: aMethod methodClass instanceSide name isMeta: aMethod methodClass isMeta
]

{ #category : 'system startup' }
SoilSourcesManager >> closeStore [

	store ifNotNil: [ store close ]
]

{ #category : 'accessing' }
SoilSourcesManager >> commentTimeStampAt: aSourcePointer [

	^ (self at: aSourcePointer soil: [ :entry | entry timestamp ] legacy: [ fallback commentTimeStampAt: aSourcePointer ]) ifNil: [
		  '' ]
]

{ #category : 'private' }
SoilSourcesManager >> currentStamp [

	^ DateAndTime now asString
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
	"Commit the sources written during aBlock in one Soil transaction. Monticello loads go through here"

	^ store batchDuring: aBlock
]

{ #category : 'writing' }
SoilSourcesManager >> ensureFlushing [

	store flush
]

{ #category : 'accessing' }
SoilSourcesManager >> entryAt: aSourcePointer [
	"Answer the SoilSourceEntry aSourcePointer points to, or nil"

	(self isSoilPointer: aSourcePointer) ifFalse: [ ^ nil ].
	^ store entryAt: (self idFromPointer: aSourcePointer)
]

{ #category : 'accessing' }
SoilSourcesManager >> fallback [

	^ fallback
]

{ #category : 'accessing' }
SoilSourcesManager >> fallback: aSourcesManager [

	fallback := aSourcesManager
]

{ #category : 'private - pointers' }
SoilSourcesManager >> idFromPointer: aSourcePointer [

	^ aSourcePointer - self class pointerTag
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
SoilSourcesManager >> import: aMethod into: newPointers [
	"Add an entry for the legacy source of aMethod, once for all the methods that share it, as the users of a trait do"

	| pointer source origin |
	pointer := aMethod sourcePointer.
	(newPointers includesKey: pointer) ifTrue: [ ^ self ].
	source := (fallback sourceCodeAt: pointer) ifNil: [ ^ self ].
	origin := aMethod origin.
	newPointers at: pointer put: (self pointerForId: (store add: (SoilMethodSourceEntry new
		   className: origin instanceSide name;
		   isMeta: origin isMeta;
		   selector: aMethod selector;
		   protocol: aMethod protocolName;
		   source: source asString;
		   timestamp: (fallback timeStampAt: pointer);
		   prior: pointer;
		   yourself)))
]

{ #category : 'import' }
SoilSourcesManager >> importAll [
	"Copy into Soil the sources of all methods and class comments that are still in the fallback's files, and point to the copies. Each copy keeps the file pointer as its prior, so the history from before stays reachable while the files are there"

	self
		importMethods;
		importComments
]

{ #category : 'import' }
SoilSourcesManager >> importComments [

	| classes newPointers |
	classes := OrderedCollection new.
	self allCommentedClassesDo: [ :class | (self isLegacyPointer: class commentSourcePointer) ifTrue: [ classes add: class ] ].
	newPointers := Dictionary new.
	store batchDuring: [
		classes do: [ :class |
			| pointer |
			pointer := class commentSourcePointer.
			(fallback sourceCodeAt: pointer) ifNotNil: [ :comment |
				newPointers at: class put: (self pointerForId: (store add: (SoilClassCommentEntry new
					   className: class name;
					   comment: comment asString;
					   timestamp: (fallback commentTimeStampAt: pointer);
					   prior: pointer;
					   yourself))) ] ] ].
	newPointers keysAndValuesDo: [ :class :pointer | class commentSourcePointer: pointer ].
	^ newPointers size
]

{ #category : 'import' }
SoilSourcesManager >> importMethods [
	"Import in batches of 5000, one Soil transaction each; a batch is pointed to only once it is committed"

	| methods newPointers stream |
	methods := OrderedCollection new.
	self allMethodsDo: [ :method | (self isLegacyPointer: method sourcePointer) ifTrue: [ methods add: method ] ].
	newPointers := Dictionary new.
	stream := methods readStream.
	[ stream atEnd ] whileFalse: [
		| batch |
		batch := stream next: 5000.
		store batchDuring: [ batch do: [ :method | self import: method into: newPointers ] ].
		batch do: [ :method | newPointers at: method sourcePointer ifPresent: [ :pointer | method sourcePointer: pointer ] ] ].
	^ newPointers size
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
SoilSourcesManager >> legacyPriorOf: anEntry [
	"Answer the first pointer in the history of anEntry that is not in Soil, or 0"

	| pointer seen |
	seen := Set new.
	pointer := anEntry prior.
	[ (self isSoilPointer: pointer) and: [ (seen includes: pointer) not ] ] whileTrue: [
		seen add: pointer.
		pointer := (self entryAt: pointer) ifNotNil: [ :entry | entry prior ] ].
	^ (self isLegacyPointer: pointer)
		  ifTrue: [ pointer ]
		  ifFalse: [ 0 ]
]

{ #category : 'private' }
SoilSourcesManager >> logFailure: anError [

	Transcript crShow: 'SoilSourcesManager: ' , anError description
]

{ #category : 'private' }
SoilSourcesManager >> normalizePointer: aSourcePointerOrNil [

	^ (aSourcePointerOrNil isNil or: [ aSourcePointerOrNil = 0 ]) ifFalse: [ aSourcePointerOrNil ]
]

{ #category : 'system startup' }
SoilSourcesManager >> openStore [

	store := SoilSourceStore onPath: self databasePath.
	store open
]

{ #category : 'private - pointers' }
SoilSourcesManager >> pointerForId: anId [

	^ self class pointerTag + anId
]

{ #category : 'accessing' }
SoilSourcesManager >> protocolAt: aSourcePointer [

	^ (self
		   at: aSourcePointer
		   soil: [ :entry | entry isMethodSource ifTrue: [ entry protocol ] ]
		   legacy: [ fallback protocolAt: aSourcePointer ]) ifNil: [ 'unfound protocol' ]
]

{ #category : 'querying' }
SoilSourcesManager >> reportString [

	^ String streamContents: [ :stream |
		  stream
			  nextPutAll: 'Soil sources: ';
			  nextPutAll: store path fullName;
			  nextPutAll: ' (';
			  print: store size;
			  nextPutAll: ' entries)';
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

	^ self at: aSourcePointer soil: [ :entry | entry string ] legacy: [ fallback sourceCodeAt: aSourcePointer ]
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

	^ (self at: aSourcePointer soil: [ :entry | entry timestamp ] legacy: [ fallback timeStampAt: aSourcePointer ]) ifNil: [ '' ]
]

{ #category : 'versions' }
SoilSourcesManager >> versionsFrom: aSourcePointer className: aClassName isMeta: aBoolean [
	"Answer the versions of a method or class comment, newest first: the entries in Soil, then the change records the fallback finds in its files"

	| versions pointer seen |
	versions := OrderedCollection new.
	seen := Set new.
	pointer := aSourcePointer.
	[ (self isSoilPointer: pointer) and: [ (seen includes: pointer) not ] ] whileTrue: [
		| entry |
		seen add: pointer.
		entry := (self entryAt: pointer) ifNil: [ ^ versions ].
		versions add: entry.
		pointer := entry prior ].
	((self isLegacyPointer: pointer) and: [ fallback respondsTo: #changeRecordsFrom:className:isMeta: ]) ifTrue: [
		versions addAll: (fallback changeRecordsFrom: pointer className: aClassName isMeta: aBoolean) ].
	^ versions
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
				written at: pointer ifPresent: [ :newPointer | method sourcePointer: newPointer ] ifAbsent: [
					(self entryAt: pointer) ifNotNil: [ :entry |
						fallback
							writeSource: entry source
							of: method
							withFooter: ''
							protocol: entry protocol
							timestamp: entry timestamp
							priorSourcePointer: (self legacyPriorOf: entry).
						written at: pointer put: method sourcePointer ] ] ] ].
		self allCommentedClassesDo: [ :class |
			(self entryAt: class commentSourcePointer) ifNotNil: [ :entry |
				class commentSourcePointer: (self legacyPriorOf: entry).
				fallback writeComment: entry comment stamp: entry timestamp of: class ] ] ]
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassCreation: aClass [

	store add: (SoilClassDefinitionEntry new
		 className: aClass instanceSide name;
		 definition: aClass definitionString;
		 timestamp: self currentStamp;
		 yourself)
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassRemoved: aClass [

	store add: (SoilClassRemovedEntry new
		 className: aClass instanceSide name;
		 timestamp: self currentStamp;
		 yourself)
]

{ #category : 'logging' }
SoilSourcesManager >> writeClassRenamed: aClass oldName: aString [

	store add: (SoilClassRenamedEntry new
		 className: aClass instanceSide name;
		 oldName: aString;
		 timestamp: self currentStamp;
		 yourself)
]

{ #category : 'writing' }
SoilSourcesManager >> writeComment: aString stamp: aStamp of: aClass [

	| id |
	id := store add: (SoilClassCommentEntry new
		       className: aClass instanceSide name;
		       comment: aString asString;
		       timestamp: aStamp;
		       prior: (self normalizePointer: aClass commentSourcePointer);
		       yourself).
	aClass commentSourcePointer: (self pointerForId: id)
]

{ #category : 'logging' }
SoilSourcesManager >> writeMethodRemoved: aMethod from: aBehavior [

	store add: (SoilMethodRemovedEntry new
		 className: aBehavior instanceSide name;
		 isMeta: aBehavior isMeta;
		 selector: aMethod selector;
		 lastSourcePointer: (self normalizePointer: aMethod sourcePointer);
		 timestamp: self currentStamp;
		 yourself)
]

{ #category : 'writing' }
SoilSourcesManager >> writeSource: source of: aMethod withFooter: footer protocol: protocol timestamp: aTimestamp priorSourcePointer: priorSourcePointer [

	| id |
	[
		id := store add: (SoilMethodSourceEntry new
			       className: aMethod methodClass instanceSide name;
			       isMeta: aMethod methodClass isMeta;
			       selector: aMethod selector;
			       protocol: protocol;
			       source: source asString;
			       timestamp: aTimestamp;
			       prior: (self normalizePointer: priorSourcePointer);
			       yourself).
		aMethod sourcePointer: (self pointerForId: id) ]
		on: Error
		do: [ :error | "keep the source in the method, as NoSourcesManager does"
			self logFailure: error.
			aMethod propertyAt: #source put: source ]
]
