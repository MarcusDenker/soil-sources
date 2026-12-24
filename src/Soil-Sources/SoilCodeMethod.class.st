"
I describe a method. version is the current SoilCodeVersion of its source. extensionPackage is the SoilCodePackage of an extension method, and nil for a method in the package of its class.

I am a cluster root of my own, so compiling a method again writes me and the new version, and not the whole class.
"
Class {
	#name : 'SoilCodeMethod',
	#superclass : 'Object',
	#instVars : [
		'selector',
		'protocol',
		'version',
		'extensionPackage'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilCodeMethod >> extensionPackage [

	^ extensionPackage
]

{ #category : 'accessing' }
SoilCodeMethod >> extensionPackage: anObject [

	extensionPackage := anObject
]

{ #category : 'accessing' }
SoilCodeMethod >> protocol [

	^ protocol
]

{ #category : 'accessing' }
SoilCodeMethod >> protocol: anObject [

	protocol := anObject
]

{ #category : 'accessing' }
SoilCodeMethod >> selector [

	^ selector
]

{ #category : 'accessing' }
SoilCodeMethod >> selector: anObject [

	selector := anObject
]

{ #category : 'accessing' }
SoilCodeMethod >> version [

	^ version
]

{ #category : 'accessing' }
SoilCodeMethod >> version: anObject [

	version := anObject
]
