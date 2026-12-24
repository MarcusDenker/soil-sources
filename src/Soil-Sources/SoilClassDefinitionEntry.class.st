"
I log that a class was created or its definition changed, with the definition string as it was then.
"
Class {
	#name : 'SoilClassDefinitionEntry',
	#superclass : 'SoilClassEntry',
	#instVars : [
		'definition'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilClassDefinitionEntry >> definition [
	^ definition
]

{ #category : 'accessing' }
SoilClassDefinitionEntry >> definition: anObject [
	definition := anObject
]

{ #category : 'accessing' }
SoilClassDefinitionEntry >> string [

	^ definition
]
