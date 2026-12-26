Class {
	#name : 'BVCDefinedTarget',
	#superclass : 'BVCFabricTarget',
	#instVars : [
		'definition'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'storage' }
BVCDefinedTarget >> checkpointVersion [
	^ { 2. definition asDictionary }
]

{ #category : 'accessing' }
BVCDefinedTarget >> console [
	^ super console definition: definition; yourself
]

{ #category : 'accessing' }
BVCDefinedTarget >> consoleClass [
	^ CFabricDefinedConsole
]

{ #category : 'accessing' }
BVCDefinedTarget >> definition [
	^ definition
]

{ #category : 'initialization' }
BVCDefinedTarget >> initializeFrom: settings [
	definition := CFabricDefinition from: (settings at: 'definition').
	super initializeFrom: settings
]

{ #category : 'activation' }
BVCDefinedTarget >> newLocalInstallation: settings [
	| matches |
	matches := BVCDevTesting subjects select: [ :subject | | account |
		account := settings verifiedAccount: (settings proofFor: subject).
		account notNil and: [ account userIdentifier = definition owner ] ].
	matches size = 1 ifFalse: [ self error: 'Local owner must have one configured DevTesting proof' ].
	^ (CFabricDeploymentCatalog new install: definition on: 'gt' by: definition owner) at: #installation
]
