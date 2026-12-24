"
I am the resident that writes the waiting changes of a SoilSourceStore. The store tells me when there are some (#noteWork). I then wait for a while, so that all changes of a burst end up in one transaction.

Delaying is fine because Epicea logs each change. So the log goes to disk before the database does: Epicea buffers its entries too, and I flush it first.

I have no description in the database. How long to wait is up to the image that writes, it is not part of the code.
"
Class {
	#name : 'SoilCodeWriter',
	#superclass : 'SoilActiveResident',
	#instVars : [
		'store',
		'window'
	],
	#category : 'Soil-Sources-Core',
	#package : 'Soil-Sources',
	#tag : 'Core'
}

{ #category : 'accessing' }
SoilCodeWriter >> name [

	^ #codeWriter
]

{ #category : 'private' }
SoilCodeWriter >> newRunStrategy [

	^ super newRunStrategy
		  window: window;
		  yourself
]

{ #category : 'running' }
SoilCodeWriter >> runStep [

	EpMonitor hasCurrent ifTrue: [ EpMonitor current sessionStore flush ].
	store flush
]

{ #category : 'private' }
SoilCodeWriter >> runStrategyClass [

	^ SoilCoalescingRunStrategy
]

{ #category : 'private' }
SoilCodeWriter >> startProcess [
	"At user priority: whoever makes the first change could run at any priority"

	process := [ self runLoop ] forkAt: Processor userSchedulingPriority named: self processName
]

{ #category : 'accessing' }
SoilCodeWriter >> store: aStore [

	store := aStore
]

{ #category : 'accessing' }
SoilCodeWriter >> window: aDuration [

	window := aDuration
]
