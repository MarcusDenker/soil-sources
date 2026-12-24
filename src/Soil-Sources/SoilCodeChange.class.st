"
I am a change waiting in a SoilSourceStore to be written.

block does the change. It gets the model and the transaction.
version is the SoilCodeVersion the change adds, or nil. If there is one, pointBlock is told the index it can be read with: provisionalIndex while I wait, and the index of its object id once it is committed.
"
Class {
	#name : 'SoilCodeChange',
	#superclass : 'Object',
	#instVars : [
		'block',
		'version',
		'pointBlock',
		'provisionalIndex'
	],
	#category : 'Soil-Sources-Core',
	#package : 'Soil-Sources',
	#tag : 'Core'
}

{ #category : 'accessing' }
SoilCodeChange >> block [

	^ block
]

{ #category : 'accessing' }
SoilCodeChange >> block: anObject [

	block := anObject
]

{ #category : 'accessing' }
SoilCodeChange >> pointBlock [

	^ pointBlock
]

{ #category : 'accessing' }
SoilCodeChange >> pointBlock: anObject [

	pointBlock := anObject
]

{ #category : 'accessing' }
SoilCodeChange >> provisionalIndex [

	^ provisionalIndex
]

{ #category : 'accessing' }
SoilCodeChange >> provisionalIndex: anObject [

	provisionalIndex := anObject
]

{ #category : 'accessing' }
SoilCodeChange >> version [

	^ version
]

{ #category : 'accessing' }
SoilCodeChange >> version: anObject [

	version := anObject
]
