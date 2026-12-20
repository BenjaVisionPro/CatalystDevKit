"
I deliver a finalized local Users or Inventory result on the Connect activation.
"
Class {
	#name : 'BVCDevTestingReply',
	#superclass : 'CRServiceWorkUnit',
	#instVars : [
		'result',
		'reply'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'execution' }
BVCDevTestingReply class >> requiredCapabilities [
	^ #()
]

{ #category : 'execution' }
BVCDevTestingReply class >> serviceClass [
	^ CCQuicService
]

{ #category : 'execution' }
BVCDevTestingReply >> executeServiceWorkInContext: context [
	reply value: result answer
]

{ #category : 'execution' }
BVCDevTestingReply >> result: completion reply: aBlock [
	result := completion.
	reply := aBlock
]
