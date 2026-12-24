"
I am the root of the database: the code of the image as objects.

classes maps the name of each class or trait to its SoilCodeClass, packages the name of each package to its SoilCodePackage, both in an on-disk index. The indexes are for finding things by name. Reading the source of a method does not use them, see SoilCodeVersion.

I hold the current state of the code. What happened to it, in which order, is for a log such as Epicea.
"
Class {
	#name : 'SoilCodeModel',
	#superclass : 'Object',
	#instVars : [
		'classes',
		'packages'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'changing' }
SoilCodeModel >> addCommentVersion: aVersion toClassNamed: aName in: aTransaction [

	| class |
	class := self ensureClassNamed: aName.
	aTransaction makeRoot: aVersion.
	aVersion prior: class comment.
	class comment: aVersion.
	aTransaction markDirty: class.
	^ aVersion
]

{ #category : 'changing' }
SoilCodeModel >> addVersion: aVersion toMethod: aSelector isMeta: isMeta inClassNamed: aName in: aTransaction [
	"Make aVersion the current source of the method, with the version there was as its prior"

	| method |
	method := (self methodNamed: aSelector isMeta: isMeta inClassNamed: aName) ifNil: [
		          | class new |
		          class := self ensureClassNamed: aName.
		          new := SoilCodeMethod new
			                 selector: aSelector;
			                 yourself.
		          aTransaction makeRoot: new.
		          (class methodsOfSide: isMeta) at: aSelector put: new.
		          aTransaction markDirty: class.
		          new ].
	aTransaction makeRoot: aVersion.
	aVersion prior: method version.
	method
		version: aVersion;
		protocol: aVersion protocol.
	aTransaction markDirty: method.
	^ aVersion
]

{ #category : 'changing' }
SoilCodeModel >> changeMethod: aSelector isMeta: isMeta inClassNamed: aName in: aTransaction using: aBlock [
	"Evaluate aBlock with the SoilCodeMethod, if there is one, and note that it changed"

	(self methodNamed: aSelector isMeta: isMeta inClassNamed: aName) ifNotNil: [ :method |
		aBlock value: method.
		aTransaction markDirty: method ]
]

{ #category : 'accessing' }
SoilCodeModel >> classNamed: aName [
	"Answer the SoilCodeClass of that name, or nil"

	^ (classes at: aName ifAbsent: [ nil ]) ifNotNil: [ :class | class theNonSoilProxy ]
]

{ #category : 'accessing' }
SoilCodeModel >> classes [

	^ classes
]

{ #category : 'accessing' }
SoilCodeModel >> classes: anObject [

	classes := anObject
]

{ #category : 'changing' }
SoilCodeModel >> defineClassNamed: aName as: aDefinition in: aTransaction [

	aTransaction markDirty: ((self ensureClassNamed: aName)
		 definition: aDefinition;
		 yourself)
]

{ #category : 'accessing' }
SoilCodeModel >> ensureClassNamed: aName [

	^ (self classNamed: aName) ifNil: [
		  | class |
		  class := SoilCodeClass new
			           name: aName;
			           yourself.
		  classes at: aName put: class.
		  class ]
]

{ #category : 'accessing' }
SoilCodeModel >> ensurePackageNamed: aName [

	^ (self packageNamed: aName) ifNil: [
		  | package |
		  package := SoilCodePackage new
			             name: aName;
			             yourself.
		  packages at: aName put: package.
		  package ]
]

{ #category : 'initialization' }
SoilCodeModel >> initializeIn: aTransaction [

	classes := self newIndexIn: aTransaction.
	packages := self newIndexIn: aTransaction
]

{ #category : 'accessing' }
SoilCodeModel >> methodNamed: aSelector isMeta: isMeta inClassNamed: aName [
	"Answer the SoilCodeMethod, or nil"

	^ (self classNamed: aName) ifNotNil: [ :class |
		  ((class methodsOfSide: isMeta) at: aSelector ifAbsent: [ nil ]) ifNotNil: [ :method | method theNonSoilProxy ] ]
]

{ #category : 'private' }
SoilCodeModel >> newIndexIn: aTransaction [
	"A skip list, as the garbage collection of Soil can not process an index on a SoilBTree"

	| index |
	index := (SoilIndexedDictionary newWithBackend: SoilSkipList)
		         keySize: 128;
		         maxLevel: 16;
		         yourself.
	aTransaction makeRoot: index.
	^ index
]

{ #category : 'accessing' }
SoilCodeModel >> packageNamed: aName [
	"Answer the SoilCodePackage of that name, or nil"

	^ (packages at: aName ifAbsent: [ nil ]) ifNotNil: [ :package | package theNonSoilProxy ]
]

{ #category : 'accessing' }
SoilCodeModel >> packages [

	^ packages
]

{ #category : 'accessing' }
SoilCodeModel >> packages: anObject [

	packages := anObject
]

{ #category : 'changing' }
SoilCodeModel >> putClassNamed: aName inPackageNamed: aPackageName tag: aTagName in: aTransaction [

	aTransaction markDirty: ((self ensureClassNamed: aName)
		 package: (self ensurePackageNamed: aPackageName);
		 tag: aTagName;
		 yourself)
]

{ #category : 'changing' }
SoilCodeModel >> removeClassNamed: aName [

	classes removeKey: aName ifAbsent: [ ]
]

{ #category : 'changing' }
SoilCodeModel >> removeMethod: aSelector isMeta: isMeta fromClassNamed: aName in: aTransaction [

	(self classNamed: aName) ifNotNil: [ :class |
		(class methodsOfSide: isMeta) removeKey: aSelector ifAbsent: [ ^ self ].
		aTransaction markDirty: class ]
]

{ #category : 'changing' }
SoilCodeModel >> removePackageNamed: aName [

	packages removeKey: aName ifAbsent: [ ]
]

{ #category : 'changing' }
SoilCodeModel >> renameClassNamed: oldName to: newName in: aTransaction [

	(self classNamed: oldName) ifNotNil: [ :class |
		self removeClassNamed: oldName.
		class name: newName.
		classes at: newName put: class.
		aTransaction markDirty: class ]
]

{ #category : 'changing' }
SoilCodeModel >> renamePackageNamed: oldName to: newName in: aTransaction [

	(self packageNamed: oldName) ifNotNil: [ :package |
		self removePackageNamed: oldName.
		package name: newName.
		packages at: newName put: package.
		aTransaction markDirty: package ]
]
