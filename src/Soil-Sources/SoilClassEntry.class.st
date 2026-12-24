"
I am an abstract entry about a class, named by its (instance side) class name.
"
Class {
	#name : 'SoilClassEntry',
	#superclass : 'SoilSourceEntry',
	#instVars : [
		'className'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilClassEntry >> className [
	^ className
]

{ #category : 'accessing' }
SoilClassEntry >> className: anObject [
	className := anObject
]

{ #category : 'printing' }
SoilClassEntry >> printOn: aStream [

	super printOn: aStream.
	aStream
		space;
		nextPutAll: className asString
]

{ #category : 'accessing' }
SoilClassEntry >> realClass [
	"Answer the class I am about if it is in the image, else nil"

	^ Smalltalk globals classNamed: className
]
