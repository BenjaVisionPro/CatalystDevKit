Class {
	#name : 'BVCDefinedTarget',
	#superclass : 'BVCFabricTarget',
	#instVars : [
		'definition'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'management' }
BVCDefinedTarget >> apply: action reviewed: prior [
	^ self apply: action reviewed: prior source: (action = 'rollback' ifFalse: [ configuration contents ])
]

{ #category : 'management' }
BVCDefinedTarget >> apply: action reviewed: prior source: source [
	^ self class lock critical: [
		(self managed and: [ prior notNil and: [ self fabricState = prior ] ])
			ifFalse: [ self error: 'Refresh the managed Fabric before applying changes' ].
		(#('provision' 'upgrade' 'rollback') includes: action)
			ifFalse: [ self error: 'Unknown deployment action' ].
		action = 'provision'
			ifTrue: [ (prior at: 'installed') ifTrue: [ self error: 'Deployment already installed' ] ]
			ifFalse: [ self console requireStopped ].
		(action ~= 'rollback' and: [ source ~= configuration contents ])
			ifTrue: [ self error: 'Configuration changed since review' ].
		report := nil.
		self console manage: action expected: (action = 'provision' ifFalse: [ prior ]) configuration: source.
		self refresh ]
]

{ #category : 'management' }
BVCDefinedTarget >> awaitActivationAfter: epoch [
	| deadline observed |
	deadline := CRPlatform current currentMillis + 45000.
	[ self refresh.
	observed := self fabricState.
	(self state = 'running' and: [ (observed at: 'claimed') and: [
		(observed at: 'generation') > epoch and: [ self placementReady ] ] ]) ifTrue: [ ^ self state ].
	CRPlatform current currentMillis >= deadline
		ifTrue: [ self error: 'Fabric activation incomplete. Refresh and inspect workers' ].
	(Delay forMilliseconds: 200) wait ] repeat
]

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

{ #category : 'management' }
BVCDefinedTarget >> deploy [
	self managed ifFalse: [ ^ super deploy ].
	self refresh.
	(self fabricState at: 'installed') ifFalse: [ self provision ].
	^ self start
]

{ #category : 'accessing' }
BVCDefinedTarget >> details [
	| rows state |
	rows := super details.
	state := self fabricState.
	(self managed and: [ state notNil ]) ifFalse: [ ^ rows ].
	rows add: {'Stone'. self console managementSettings at: 'stone'}.
	(state at: 'installed') ifTrue: [
		rows add: {'Release'. state at: 'release'}; add: {'Deployment version'. state at: 'version'};
			add: {'Activation'. state at: 'generation'}; add: {'Routes claimed'. state at: 'claimed'};
			add: {'Workers reserved'. state at: 'reserved'}; add: {'Stone worker limit'. state at: 'workerLimit'};
			add: {'Release history'. ' → ' join: (state at: 'history')} ].
	^ rows
]

{ #category : 'management' }
BVCDefinedTarget >> fabricState [
	^ report ifNotNil: [ report at: 'fabric' ifAbsent: [ nil ] ]
]

{ #category : 'initialization' }
BVCDefinedTarget >> initializeFrom: settings [
	definition := CFabricDefinition from: (settings at: 'definition').
	super initializeFrom: settings
]

{ #category : 'management' }
BVCDefinedTarget >> managed [
	^ self isLocal not and: [ (project / 'config' / 'bvc' / 'fabric.json') isFile ]
]

{ #category : 'management' }
BVCDefinedTarget >> managementAction [
	| current |
	current := self fabricState.
	current ifNil: [ ^ nil ].
	(current at: 'installed') ifFalse: [ ^ 'provision' ].
	self state = 'running' ifTrue: [ ^ 'restart' ].
	self state = 'stopped' ifFalse: [ ^ nil ].
	(current at: 'reserved') > 0 ifTrue: [ ^ 'retire' ].
	^ (current at: 'release') = 'core-1' ifTrue: [ 'upgrade' ] ifFalse: [ 'rollback' ]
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

{ #category : 'management' }
BVCDefinedTarget >> placementReady [
	| observed groups policy |
	observed := self fabricState.
	groups := (observed at: 'groups') collect: [ :group | group collect: [ :role | role asSymbol ] ].
	policy := CFabricPlacement new groups: groups limit: definition gemLimit.
	^ policy matches: report version: (observed at: 'configurationVersion') runtime: definition runtimeName
]

{ #category : 'management' }
BVCDefinedTarget >> provision [
	^ self apply: 'provision' reviewed: self fabricState
]

{ #category : 'management' }
BVCDefinedTarget >> refresh [
	| observed |
	self managed ifFalse: [ ^ super refresh ].
	[ observed := self console manage: 'inspect' expected: nil configuration: nil.
	(observed at: 'installed')
		ifFalse: [ report := Dictionary new at: 'state' put: 'unconfigured'; at: 'workers' put: #();
			at: 'configurationVersion' put: 0; yourself ]
		ifTrue: [
			super refresh.
			(report at: 'configurationVersion') = (observed at: 'configurationVersion')
				ifFalse: [ self error: 'Runtime changed during observation' ] ].
	report at: 'fabric' put: observed ]
		on: Error do: [ :error | report := nil. error pass ].
	^ self state
]

{ #category : 'management' }
BVCDefinedTarget >> restart [
	self managed ifFalse: [ self error: 'Managed GemStone deployment required' ].
	^ self class lock critical: [
		self stopManaged.
		self startManaged ]
]

{ #category : 'management' }
BVCDefinedTarget >> rollback [
	^ self apply: 'rollback' reviewed: self fabricState
]

{ #category : 'management' }
BVCDefinedTarget >> start [
	self managed ifFalse: [ ^ super start ].
	^ self class lock critical: [
		self refresh.
		self startManaged ]
]

{ #category : 'management' }
BVCDefinedTarget >> startManaged [
	| expected |
	self state = 'stopped' ifFalse: [ self error: 'Provision and stop this deployment first' ].
	expected := self fabricState.
	self console requireStopped.
	self console manage: 'reserve' expected: expected configuration: nil.
	report := nil.
	self console start.
	self awaitActivationAfter: (expected at: 'generation')
]

{ #category : 'management' }
BVCDefinedTarget >> stop [
	self managed ifFalse: [ ^ super stop ].
	^ self class lock critical: [ self stopManaged ]
]

{ #category : 'management' }
BVCDefinedTarget >> stopManaged [
	self refresh.
	self state = 'stopped' ifFalse: [ self console stop ].
	self console requireStopped.
	self refresh.
	self console manage: 'retire' expected: self fabricState configuration: nil.
	^ self refresh
]

{ #category : 'accessing' }
BVCDefinedTarget >> summary [
	| state |
	state := self fabricState.
	(state isNil or: [ (state at: 'installed') not ]) ifTrue: [ ^ super summary ].
	^ (state at: 'release') , ' · ' , super summary
]

{ #category : 'management' }
BVCDefinedTarget >> upgrade [
	^ self apply: 'upgrade' reviewed: self fabricState
]
