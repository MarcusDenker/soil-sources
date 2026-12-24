"
I describe a package. Classes and extension methods refer to me, so renaming a package changes only me.
"
Class {
	#name : 'SoilCodePackage',
	#superclass : 'Object',
	#instVars : [
		'name'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilCodePackage >> name [

	^ name
]

{ #category : 'accessing' }
SoilCodePackage >> name: anObject [

	name := anObject
]
