"
I load Soil-Sources, a sources manager that keeps the source code of the image in a Soil database.

	Metacello new
		baseline: 'SoilSources';
		repository: 'tonel:///path/to/soil-sources/src';
		onConflictUseLoaded;
		load.

Groups: default (core and tests), Core.
"
Class {
	#name : 'BaselineOfSoilSources',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfSoilSources',
	#package : 'BaselineOfSoilSources'
}

{ #category : 'baselines' }
BaselineOfSoilSources >> baseline: spec [

	<baseline>
	spec for: #common do: [
		spec baseline: 'Soil' with: [ spec repository: 'github://ApptiveGrid/Soil:main/src' ].
		spec
			package: 'Soil-Sources' with: [ spec requires: #( 'Soil' ) ];
			package: 'Soil-Sources-Tests' with: [ spec requires: #( 'Soil-Sources' ) ].
		spec
			group: 'Core' with: #( 'Soil-Sources' );
			group: 'default' with: #( 'Soil-Sources' 'Soil-Sources-Tests' ) ]
]
