"
I am the root of the database: the code of the image as objects.

classes maps the name of each class or trait to its SoilCodeClass, in an on-disk index. The index is for finding a class by name. Reading the source of a method does not use it, see SoilCodeVersion.

I hold the current state of the code. What happened to it, in which order, is for a log such as Epicea.
"
Class {
	#name : 'SoilCodeModel',
	#superclass : 'Object',
	#instVars : [
		'classes'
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

{ #category : 'initialization' }
SoilCodeModel >> initializeIn: aTransaction [
	"A skip list, as the garbage collection of Soil can not process an index on a SoilBTree"

	classes := (SoilIndexedDictionary newWithBackend: SoilSkipList)
		           keySize: 128;
		           maxLevel: 16;
		           yourself.
	aTransaction makeRoot: classes
]

{ #category : 'accessing' }
SoilCodeModel >> methodNamed: aSelector isMeta: isMeta inClassNamed: aName [
	"Answer the SoilCodeMethod, or nil"

	^ (self classNamed: aName) ifNotNil: [ :class |
		  ((class methodsOfSide: isMeta) at: aSelector ifAbsent: [ nil ]) ifNotNil: [ :method | method theNonSoilProxy ] ]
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
SoilCodeModel >> renameClassNamed: oldName to: newName in: aTransaction [

	(self classNamed: oldName) ifNotNil: [ :class |
		self removeClassNamed: oldName.
		class name: newName.
		classes at: newName put: class.
		aTransaction markDirty: class ]
]
