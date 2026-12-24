"
I am one entry of the source log kept in a Soil database. I replace a chunk of the .sources or .changes file.

Every entry gets a unique, increasing integer id when it is added to a SoilSourceStore. The ids order the log: iterating entries by id replays the history of the image like reading a .changes file from the top.

My subclasses hold what a chunk held: method source, a class comment, or a log record such as a class definition or a removal.
"
Class {
	#name : 'SoilSourceEntry',
	#superclass : 'Object',
	#instVars : [
		'id',
		'timestamp'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'converting' }
SoilSourceEntry >> asRingDefinition [
	"Answer a Ring definition for the version browser, or nil when the entry is not a version of something"

	^ nil
]

{ #category : 'accessing' }
SoilSourceEntry >> id [
	^ id
]

{ #category : 'accessing' }
SoilSourceEntry >> id: anObject [
	id := anObject
]

{ #category : 'testing' }
SoilSourceEntry >> isMethodSource [

	^ false
]

{ #category : 'printing' }
SoilSourceEntry >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: id;
		nextPut: $)
]

{ #category : 'accessing' }
SoilSourceEntry >> prior [
	"Answer the source pointer of the previous version, or nil"

	^ nil
]

{ #category : 'accessing' }
SoilSourceEntry >> string [
	"Answer the text this entry holds, as a chunk of a .changes file would"

	^ nil
]

{ #category : 'accessing' }
SoilSourceEntry >> timestamp [
	^ timestamp
]

{ #category : 'accessing' }
SoilSourceEntry >> timestamp: anObject [
	timestamp := anObject
]
