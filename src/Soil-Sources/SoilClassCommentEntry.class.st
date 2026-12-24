"
I hold one version of a class comment. A class points to me through its commentSourcePointer; prior is the pointer of the previous version.
"
Class {
	#name : 'SoilClassCommentEntry',
	#superclass : 'SoilClassEntry',
	#instVars : [
		'comment',
		'prior'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'converting' }
SoilClassCommentEntry >> asRingDefinition [

	^ (RGCommentDefinition class: self realClass)
		  content: comment;
		  stamp: timestamp;
		  yourself
]

{ #category : 'accessing' }
SoilClassCommentEntry >> comment [
	^ comment
]

{ #category : 'accessing' }
SoilClassCommentEntry >> comment: anObject [
	comment := anObject
]

{ #category : 'accessing' }
SoilClassCommentEntry >> prior [
	^ prior
]

{ #category : 'accessing' }
SoilClassCommentEntry >> prior: anObject [
	prior := anObject
]

{ #category : 'accessing' }
SoilClassCommentEntry >> string [

	^ comment
]
