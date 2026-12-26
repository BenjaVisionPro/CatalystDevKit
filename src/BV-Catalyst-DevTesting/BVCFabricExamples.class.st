Class {
	#name : 'BVCFabricExamples',
	#superclass : 'Object',
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'examples' }
BVCFabricExamples >> deploymentDefinition [
	<gtExample>
	<noTest>
	| definition settings target console options config copy first |
	definition := CFabricMessagingExamples new definitionFor: 'alpha' application: 'notes' runtime: 'alpha-notes'.
	settings := Dictionary new at: 'kind' put: 'GT'; at: 'name' put: 'Sample';
		at: 'definition' put: definition asDictionary; yourself.
	target := BVCFabricTarget fromProfile: (STONJSON fromString: (STONJSON toString: settings)).
	self assert: target definition asDictionary equals: definition asDictionary.
	self assert: (target details includes: {'Application'. 'notes'}).
	self should: [ BVCFabricTarget fromProfile: (settings copy at: 'definition' put: nil; yourself) ] raise: Error.
	first := definition asDictionary.
	first at: 'runtime' put: CFabricHostContract runtimeName.
	self should: [ CFabricDefinition from: first ] raise: Error.
	self assert: definition runtimeName equals: 'alpha-notes'.
	console := CFabricDefinedConsole new definition: target definition; yourself.
	options := BVCFabricTarget settings.
	config := console configurationFor: options serverOptions library: options gateway libraryPath.
	copy := CRRuntimeConfigurationCodec fromString: (CRRuntimeConfigurationCodec toStringPretty: config).
	self assert: (definition validateConfiguration: copy) gemLimit equals: 1.
	self assert: copy validate isValid.
	self should: [ console configurationFor: options serverOptions library: options gateway libraryPath
		placement: (CFabricPlacement isolate: #(inventory) limit: 2) ] raise: Error.
	(copy services detect: [ :service | service identifier = #gateway ]) principal: 'other'.
	self should: [ definition validateConfiguration: copy ] raise: Error.
	^ target
]

{ #category : 'examples' }
BVCFabricExamples >> distinctProofs [
	<gtExample>
	| dir proof settings |
	dir := FileSystem memory root.
	(dir / 'editor') ensureCreateDirectory.
	dir / 'fabric.json' writeStreamDo: [ :out | out nextPutAll: '{"gatewayName":"Test"}' ].
	settings := BVCDevTesting new directory: dir; yourself.
	proof := String new: 64 withAll: $a.
	BVCDevTesting subjects do: [ :name |
		dir / 'editor' / (name , '.json') writeStreamDo: [ :out |
			STONJSON put: (Dictionary new at: 'gatewayName' put: 'Test'; at: 'signInProofs' put: {proof}; yourself) onStream: out ] ].
	self assert: (settings subjectForProof: proof utf8Encoded) isNil.
	self assert: (settings subjectForProof: #[]) isNil.
	self should: [ settings validateAccounts ] raise: Error.
	^ self
]

{ #category : 'examples' }
BVCFabricExamples >> homeCard [
	<gtExample>
	| panel card |
	panel := BVCDevKitHome new getStartedSection catalystRuntimesCard create.
	panel forceLayout.
	card := panel children first.
	self assert: card class equals: BVCFabricCard.
	self assert: (card formForLocal: true) children size equals: 7.
	self assert: (card formForLocal: false) children size equals: 10.
	^ panel
]

{ #category : 'examples' }
BVCFabricExamples >> invalidProfiles [
	<gtExample>
	#('' '../x' 'a.b' 'bad/name') do: [ :name |
		self should: [ BVCFabricTarget new initializeFrom: (Dictionary new at: 'kind' put: 'GT'; at: 'name' put: name; yourself) ] raise: Error ].
	self should: [ BVCFabricTarget new initializeFrom: (Dictionary new at: 'kind' put: 'unknown'; at: 'name' put: 'test'; yourself) ] raise: Error.
	^ self
]

{ #category : 'examples' }
BVCFabricExamples >> managementCard [
	<gtExample>
	<noTest>
	| card targets |
	card := self homeCard children first.
	targets := BVCFabricTarget targets select: #managed.
	self assert: targets notEmpty.
	targets do: [ :target | | action |
		target refresh.
		action := target managementAction.
		self assert: (card rowFor: target) children notEmpty.
		self assert: target details notEmpty.
		action ifNotNil: [
			self assert: (card managementForm: target action: action) children last class equals: BrButton ] ].
	^ card
]

{ #category : 'examples' }
BVCFabricExamples >> projectProfiles [
	<gtExample>
	<noTest>
	| target settings |
	target := BVCFabricTarget targets detect: [ :each | each name = 'DevTesting' ].
	self assert: target isLocal.
	self assert: (BVCFabricTarget targets collect: #name) asSet size equals: BVCFabricTarget targets size.
	self should: [ BVCFabricTarget createLocal: 'devtesting' ] raise: Error.
	settings := BVCFabricTarget settings.
	settings validateAccounts.
	self assert: settings gateway allowedOperations equals: CFabricEditorContract operations.
	^ target
]

{ #category : 'examples' }
BVCFabricExamples >> protectedDeployment [
	<gtExample>
	<noTest>
	| target |
	target := BVCFabricTarget targets detect: [ :entry | entry isLocal not and: [ entry definition isEditor ] ].
	self assert: target refresh equals: 'running'.
	self assert: target deploymentConfiguration validate isValid.
	self should: [ target console requireStopped ] raise: Error.
	^ target
]

{ #category : 'asserting' }
BVCFabricExamples >> should: action raise: exceptionClass [
	self assert: ([ action value. false ] on: exceptionClass do: [ :error | true ])
]
