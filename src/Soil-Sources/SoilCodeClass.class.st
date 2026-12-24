"
I describe a class or trait: its definition string, its SoilCodePackage and the name of its tag there, the current SoilCodeVersion of its comment, and the SoilCodeMethods of both sides by selector.
"
Class {
	#name : 'SoilCodeClass',
	#superclass : 'Object',
	#instVars : [
		'name',
		'definition',
		'comment',
		'instanceMethods',
		'classMethods',
		'package',
		'tag'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilCodeClass >> comment [

	^ comment
]

{ #category : 'accessing' }
SoilCodeClass >> comment: anObject [

	comment := anObject
]

{ #category : 'accessing' }
SoilCodeClass >> definition [

	^ definition
]

{ #category : 'accessing' }
SoilCodeClass >> definition: anObject [

	definition := anObject
]

{ #category : 'initialization' }
SoilCodeClass >> initialize [

	super initialize.
	instanceMethods := Dictionary new.
	classMethods := Dictionary new
]

{ #category : 'accessing' }
SoilCodeClass >> methodsOfSide: isMeta [

	^ isMeta
		  ifTrue: [ classMethods ]
		  ifFalse: [ instanceMethods ]
]

{ #category : 'accessing' }
SoilCodeClass >> name [

	^ name
]

{ #category : 'accessing' }
SoilCodeClass >> name: anObject [

	name := anObject
]

{ #category : 'accessing' }
SoilCodeClass >> package [

	^ package
]

{ #category : 'accessing' }
SoilCodeClass >> package: anObject [

	package := anObject
]

{ #category : 'printing' }
SoilCodeClass >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: name asString;
		nextPut: $)
]

{ #category : 'accessing' }
SoilCodeClass >> tag [

	^ tag
]

{ #category : 'accessing' }
SoilCodeClass >> tag: anObject [

	tag := anObject
]
