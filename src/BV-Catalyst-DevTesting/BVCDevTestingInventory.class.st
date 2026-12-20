"
I publish a development-only capability for the Gear service.
"
Class {
	#name : 'BVCDevTestingInventory',
	#superclass : 'CGInventoryService',
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'execution' }
BVCDevTestingInventory >> start [
	super start.
	self
		provideCapability: BVCDevTestingInventoryCapability
		instance: (BVCDevTestingInventoryCapability service: self)
]
