"
I check registration and identity mapping without starting native transport or changing a saved loadout.
"
Class {
	#name : 'BVCDevTestingExamples',
	#superclass : 'Object',
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'examples' }
BVCDevTestingExamples >> configuredRegistryEntry [
	<gtExample>
	| registry runtime |
	registry := CRRuntimeRegistry new.
	runtime := CRRuntime new
			label: 'DevTesting';
			yourself.
	registry register: runtime.
	self assert: (BVCDevTesting new installIn: registry) == runtime.
	self assert: registry runtimes size equals: 1.
	self assert: runtime configuration isNil.
	^ runtime
]

{ #category : 'examples' }
BVCDevTestingExamples >> projectRuntime [
	<gtExample>
	<notest>
	| runtime config connect |
	runtime := CRRuntimeRegistry default runtimeNamed: 'DevTesting'.
	self assert: runtime notNil.
	config := runtime configuration.
	self assert: config validate isValid.
	self assert: config topology hosts size equals: 1.
	connect := config serviceConfigurationNamed: #connect.
	self assert: connect applicationClass equals: BVCDevTestingGateway.
	#(users inventory)
		do: [ :name | 
			self assert: (connect bindingNamed: name) serviceIdentifier equals: name.
			self assert: (config serviceConfigurationNamed: name) isAuthoritative ].
	BVCDevTesting subjects
		do: [ :name | 
			| user |
			user := CUUsers getUser: name.
			self assert: user userIdentifier equals: name.
			self assert: user isSuperUser not ].
	^ runtime
]

{ #category : 'examples' }
BVCDevTestingExamples >> rejectAmbiguousSignIn [
	<gtExample>
	| dir settings proof |
	dir := FileSystem memory root.
	dir / 'gateway.json'
		writeStreamDo: [ :s | s nextPutAll: '{"gatewayName":"Editor"}' ].
	settings := BVCDevTesting new
			directory: dir;
			yourself.
	proof := 'one-use-fixture'.
	BVCDevTesting subjects
		do: [ :name | 
			dir / (name , '.json')
				writeStreamDo: [ :s | 
					STONJSON
						put: (Dictionary new
								at: 'gatewayName' put: 'Editor';
								at: 'signInProofs' put: {proof};
								yourself)
						onStream: s ] ].
	self assert: (settings subjectForProof: proof utf8Encoded) isNil.
	self assert: (settings subjectForProof: #[]) isNil.
	^ settings
]
