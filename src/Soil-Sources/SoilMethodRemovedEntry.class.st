"
I log that a method was removed. lastSourcePointer points to its last source, so a removed method can be recovered.
"
Class {
	#name : 'SoilMethodRemovedEntry',
	#superclass : 'SoilClassEntry',
	#instVars : [
		'isMeta',
		'selector',
		'lastSourcePointer'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilMethodRemovedEntry >> isMeta [
	^ isMeta
]

{ #category : 'accessing' }
SoilMethodRemovedEntry >> isMeta: anObject [
	isMeta := anObject
]

{ #category : 'accessing' }
SoilMethodRemovedEntry >> lastSourcePointer [
	^ lastSourcePointer
]

{ #category : 'accessing' }
SoilMethodRemovedEntry >> lastSourcePointer: anObject [
	lastSourcePointer := anObject
]

{ #category : 'accessing' }
SoilMethodRemovedEntry >> selector [
	^ selector
]

{ #category : 'accessing' }
SoilMethodRemovedEntry >> selector: anObject [
	selector := anObject
]
