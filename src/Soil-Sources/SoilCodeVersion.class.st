"
I am one version of the source of a method, or of a class comment. I never change once written.

The index of my Soil object id is what a CompiledMethod holds as its sourcePointer. Reading a source is thus one read by object id, without an index.

prior is the version before me. It also keeps that version reachable, as the garbage collection of Soil removes what the root does not reach, and does not know about the pointers in the image.
legacyPrior is for the oldest version only: the pointer of the version before it in the .sources or .changes file.
"
Class {
	#name : 'SoilCodeVersion',
	#superclass : 'Object',
	#instVars : [
		'source',
		'timestamp',
		'protocol',
		'prior',
		'legacyPrior'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'accessing' }
SoilCodeVersion >> legacyPrior [

	^ legacyPrior
]

{ #category : 'accessing' }
SoilCodeVersion >> legacyPrior: anObject [

	legacyPrior := anObject
]

{ #category : 'accessing' }
SoilCodeVersion >> prior [

	^ prior
]

{ #category : 'accessing' }
SoilCodeVersion >> prior: anObject [

	prior := anObject
]

{ #category : 'accessing' }
SoilCodeVersion >> protocol [

	^ protocol
]

{ #category : 'accessing' }
SoilCodeVersion >> protocol: anObject [

	protocol := anObject
]

{ #category : 'accessing' }
SoilCodeVersion >> source [

	^ source
]

{ #category : 'accessing' }
SoilCodeVersion >> source: anObject [

	source := anObject
]

{ #category : 'accessing' }
SoilCodeVersion >> timestamp [

	^ timestamp
]

{ #category : 'accessing' }
SoilCodeVersion >> timestamp: anObject [

	timestamp := anObject
]
