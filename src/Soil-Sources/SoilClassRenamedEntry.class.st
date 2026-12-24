"
I log that a class was renamed from oldName to className.
"
Class {
	#name : 'SoilClassRenamedEntry',
	#superclass : 'SoilClassEntry',
	#instVars : [
		'oldName'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilClassRenamedEntry >> oldName [
	^ oldName
]

{ #category : 'accessing' }
SoilClassRenamedEntry >> oldName: anObject [
	oldName := anObject
]
