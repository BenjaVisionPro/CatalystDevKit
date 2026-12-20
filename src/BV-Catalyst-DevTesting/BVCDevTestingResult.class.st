"
I retain a finalized in-memory result for the local Connect completion command.
"
Class {
	#name : 'BVCDevTestingResult',
	#superclass : 'CRWorkUnitResultCompletion',
	#instVars : [
		'answer'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'execution' }
BVCDevTestingResult >> acceptResult: value in: context onWorker: worker [
	answer := value
]

{ #category : 'execution' }
BVCDevTestingResult >> acceptsInMemoryFinalization [
	^ true
]

{ #category : 'execution' }
BVCDevTestingResult >> afterCommit [
	^ true
]

{ #category : 'execution' }
BVCDevTestingResult >> afterFinalization [
	^ true
]

{ #category : 'execution' }
BVCDevTestingResult >> answer [
	^ self state = #completed ifTrue: [ answer ]
]
