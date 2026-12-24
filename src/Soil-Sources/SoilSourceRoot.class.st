"
I am the root object of a Soil source database.

entries maps each entry id to its SoilSourceEntry, in an on-disk index (SoilIndexedDictionary with a SoilSkipList backend). nextId is the id the next entry gets.
"
Class {
	#name : 'SoilSourceRoot',
	#superclass : 'Object',
	#instVars : [
		'entries',
		'nextId',
		'formatVersion'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilSourceRoot >> entries [
	^ entries
]

{ #category : 'accessing' }
SoilSourceRoot >> entries: anObject [
	entries := anObject
]

{ #category : 'accessing' }
SoilSourceRoot >> formatVersion [
	^ formatVersion
]

{ #category : 'accessing' }
SoilSourceRoot >> formatVersion: anObject [
	formatVersion := anObject
]

{ #category : 'accessing' }
SoilSourceRoot >> nextId [
	^ nextId
]

{ #category : 'accessing' }
SoilSourceRoot >> nextId: anObject [
	nextId := anObject
]
