"
I hold one version of the source of a method. A CompiledMethod points to me through its sourcePointer.

prior is the source pointer of the previous version of the method (a Soil pointer, a pointer into the legacy .sources/.changes files, or nil), so following it walks the method's history.
"
Class {
	#name : 'SoilMethodSourceEntry',
	#superclass : 'SoilClassEntry',
	#instVars : [
		'isMeta',
		'selector',
		'protocol',
		'source',
		'prior'
	],
	#category : 'Soil-Sources-Model',
	#package : 'Soil-Sources',
	#tag : 'Model'
}

{ #category : 'converting' }
SoilMethodSourceEntry >> asRingDefinition [

	^ (RGMethodDefinition named: selector)
		  parentName: self methodClassName;
		  isMeta: isMeta;
		  sourceCode: source;
		  protocol: protocol;
		  stamp: timestamp;
		  yourself
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> isMeta [
	^ isMeta
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> isMeta: anObject [
	isMeta := anObject
]

{ #category : 'testing' }
SoilMethodSourceEntry >> isMethodSource [

	^ true
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> methodClassName [

	^ isMeta
		  ifTrue: [ className , ' class' ]
		  ifFalse: [ className ]
]

{ #category : 'printing' }
SoilMethodSourceEntry >> printOn: aStream [

	aStream
		nextPutAll: self class name;
		nextPut: $(;
		print: id;
		nextPutAll: ') ';
		nextPutAll: self methodClassName asString;
		nextPutAll: '>>';
		print: selector
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> prior [
	^ prior
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> prior: anObject [
	prior := anObject
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> protocol [
	^ protocol
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> protocol: anObject [
	protocol := anObject
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> selector [
	^ selector
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> selector: anObject [
	selector := anObject
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> source [
	^ source
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> source: anObject [
	source := anObject
]

{ #category : 'accessing' }
SoilMethodSourceEntry >> string [

	^ source
]
