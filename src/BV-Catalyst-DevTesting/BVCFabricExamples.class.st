Class {
	#name : 'BVCFabricExamples',
	#superclass : 'Object',
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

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
	self assert: (card formForLocal: true) children size equals: 5.
	self assert: (card formForLocal: false) children size equals: 8.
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
	self assert: settings gateway allowedOperations equals: CFabricEditorMigration operations.
	^ target
]

{ #category : 'examples' }
BVCFabricExamples >> protectedDeployment [
	<gtExample>
	<noTest>
	| target |
	target := BVCFabricTarget targets detect: [ :entry | entry isLocal not ].
	self assert: target refresh equals: 'running'.
	self assert: target deploymentConfiguration validate isValid.
	self should: [ target console requireStopped ] raise: Error.
	^ target
]

{ #category : 'asserting' }
BVCFabricExamples >> should: action raise: exceptionClass [
	self assert: ([ action value. false ] on: exceptionClass do: [ :error | true ])
]
