Class {
	#name : 'BVCFabricCard',
	#superclass : 'CRRuntimeCardWidget',
	#instVars : [
		'rows',
		'feedback',
		'busy'
	],
	#category : 'BV-Catalyst-DevTesting',
	#package : 'BV-Catalyst-DevTesting'
}

{ #category : 'building' }
BVCFabricCard >> addButton: text local: local [
	^ (self button: text id: (local ifTrue: [ #createLocalFabric ] ifFalse: [ #addGemStoneFabric ]) do: [ ])
		addAptitude: (BrGlamorousWithExplicitDropdownAptitude new
			handle: [ self button: text id: #fabricHandle do: [ ] ]
			content: [ self formForLocal: local ]);
		yourself
]

{ #category : 'management' }
BVCFabricCard >> addManagementFor: target to: actions [
	| action label |
	action := target managementAction.
	action ifNil: [ ^ self ].
	label := action = 'retire' ifTrue: [ 'Release reservation' ] ifFalse: [ action capitalized ].
	actions addChild: ((self button: label id: #manageFabric do: [ ])
		addAptitude: (BrGlamorousWithExplicitDropdownAptitude new
			handle: [ self button: label id: #manageHandle do: [ ] ]
			content: [ self managementForm: target action: action ]);
		yourself)
]

{ #category : 'initialization' }
BVCFabricCard >> buildContent [
	busy := false.
	feedback := self caption: 'Local GT uses a private store. GemStone uses the selected BVC project.'.
	rows := BrVerticalPane new hMatchParent; vFitContent; yourself.
	self addChild: self createToolbar;
		addChild: (rows asScrollableElement constraintsDo: [ :c | c horizontal matchParent. c vertical matchParent ]) as: #fabricTargets;
		addChild: feedback as: #fabricFeedback.
	self updateContent.
	self enqueueTask: (BlRepeatedTaskAction new delay: 30 seconds; action: [ self monitorTargets ]; yourself)
]

{ #category : 'building' }
BVCFabricCard >> button: text id: identifier do: action [
	^ BrButton new aptitude: BrGlamorousButtonWithLabelAptitude new;
		label: text; id: identifier; margin: (BlInsets left: 4); action: action; yourself
]

{ #category : 'building' }
BVCFabricCard >> caption: text [
	^ BrLabel new aptitude: BrGlamorousLabelAptitude new; text: text; fitContent; yourself
]

{ #category : 'building' }
BVCFabricCard >> createToolbar [
	^ BrHorizontalPane new hMatchParent; vFitContent; alignCenter;
		addChild: self createTitleLabel;
		addChild: (self addButton: '+ Local GT' local: true);
		addChild: (self addButton: '+ GemStone' local: false);
		addChild: (self button: 'Refresh' id: #refreshFabrics do: [ self refreshTargets ]);
		yourself
]

{ #category : 'building' }
BVCFabricCard >> deploymentForm: target [
	^ BrVerticalPane new fitContent; padding: (BlInsets all: 12);
		addChild: (self caption: ('Configure and start ' , target name) asRopedText bold);
		addChild: (self caption: target definition label);
		addChild: (self caption: target definition runtimeName);
		addChild: (self caption: target project fullName);
		addChild: (self caption: target configurationPath);
		addChild: (self button: 'Deploy' id: #confirmFabricDeploy do: [ :btn |
			btn fireEvent: BrDropdownHideWish new.
			self run: 'Deploying ' , target name do: [ target deploy ] ]);
		yourself
]

{ #category : 'building' }
BVCFabricCard >> fieldIn: form label: label [
	| field |
	field := BrEditor new aptitude: BrGlamorousRegularEditorAptitude new; beEditable; text: ''; hMatchParent; vExact: 32; background: self theme default contentBackground; border: (BlBorder paint: Color lightGray); margin: (BlInsets top: 4 bottom: 8); yourself.
	form addChild: (self caption: label); addChild: field.
	^ field
]

{ #category : 'building' }
BVCFabricCard >> formForLocal: local [
	| form field folder file error manifest |
	form := BrVerticalPane new hExact: 440; vFitContent; padding: (BlInsets all: 12); yourself.
	field := self fieldIn: form label: (local ifTrue: [ 'New local GT Fabric' ] ifFalse: [ 'GemStone Fabric name' ]).
	local ifTrue: [ form addChild: (self caption: 'Independent data. Only one local Gateway can run.') ]
		ifFalse: [
			folder := self fieldIn: form label: 'Provisioned BVC project directory'.
			file := self fieldIn: form label: 'Reviewed Runtime configuration (.ston)' ].
	manifest := self fieldIn: form label: 'Definition JSON path (blank uses That Game)'.
	manifest id: #fabricDefinition.
	error := self caption: ''.
	form addChild: error; addChild: (self button: (local ifTrue: [ 'Create' ] ifFalse: [ 'Register' ]) id: #saveFabric do: [ :btn |
		[ | settings |
		settings := Dictionary new at: 'name' put: field text asString trimBoth;
			at: 'kind' put: (local ifTrue: [ 'GT' ] ifFalse: [ 'GemStone' ]); yourself.
		local ifFalse: [ settings at: 'project' put: folder text asString trimBoth;
			at: 'configuration' put: file text asString trimBoth ].
		BVCFabricTarget register: settings definitionFile: manifest text asString trimBoth.
		btn fireEvent: BrDropdownHideWish new.
		self updateContent ]
			on: Error do: [ :e | error text: e messageText ] ]).
	^ form
]

{ #category : 'management' }
BVCFabricCard >> manage: target action: action reviewed: prior source: source [
	target fabricState = prior ifFalse: [ self error: 'Deployment changed since review' ].
	action = 'restart' ifTrue: [ ^ target restart ].
	action = 'retire' ifTrue: [ ^ target stop ].
	^ target apply: action reviewed: prior source: source
]

{ #category : 'management' }
BVCFabricCard >> managementForm: target action: action [
	| form prior source title |
	action = 'recover' ifTrue: [ ^ self recoveryForm: target ].
	prior := target fabricState.
	title := Dictionary new at: 'provision' put: 'Provision core-1'; at: 'upgrade' put: 'Upgrade to core-2';
		at: 'rollback' put: 'Restore core-1 configuration'; at: 'restart' put: 'Restart saved deployment';
		at: 'retire' put: 'Release stopped reservation'; at: action.
	form := BrVerticalPane new fitContent; padding: (BlInsets all: 12); yourself.
	form addChild: (self caption: title asRopedText bold);
		addChild: (self caption: target definition label);
		addChild: (self caption: ((target console managementSettings at: 'stone') , ' · ' , target definition runtimeName)).
	(prior at: 'installed') ifTrue: [
		form addChild: (self caption: ((prior at: 'release') , ' · deployment v' , (prior at: 'version') asString ,
			' · configuration v' , (prior at: 'configurationVersion') asString)) ].
	(#('provision' 'upgrade') includes: action) ifTrue: [ | config policy gateway |
		source := target configurationPath asFileReference contents.
		config := CRRuntimeConfigurationCodec fromString: source.
		policy := target definition validateConfiguration: config.
		gateway := config services detect: [ :service | service identifier = #gateway ].
		form addChild: (self caption: target configurationPath);
			addChild: (self caption: ((gateway nativeOptions at: 'bind') , ' · capacity ' ,
				(gateway nativeOptions at: 'capacity' ifAbsent: [ 'default' ]) asString , ' · worker limit ' , policy gemLimit asString)) ].
	action = 'rollback' ifTrue: [ form addChild: (self caption: 'Current application data is retained.') ].
	form addChild: (self button: title id: #confirmManagement do: [ :button |
		button fireEvent: BrDropdownHideWish new.
		self run: title do: [
			self manage: target action: action reviewed: prior source: source ] ]).
	^ form
]

{ #category : 'monitoring' }
BVCFabricCard >> monitorTargets [
	| targets snapshot before |
	(busy or: [ self userData at: #monitoringFabric ifAbsent: [ false ] ]) ifTrue: [ ^ self ].
	targets := BVCFabricTarget targets select: #managed.
	targets isEmpty ifTrue: [ ^ self ].
	snapshot := [ targets collect: [ :target | { target state. target health. target fabricState } ] ].
	before := snapshot value.
	self userData at: #monitoringFabric put: true.
	self withAsyncFutureDo: [ :future |
		future whenSuccess: [ :element :ignored |
			self userData at: #monitoringFabric put: false.
			(busy not and: [ before ~= snapshot value ]) ifTrue: [ self updateContent ] ];
			whenError: [ :element :error |
				self userData at: #monitoringFabric put: false.
				busy ifFalse: [ feedback text: 'Monitoring unavailable'. self updateContent ] ];
			future: [ BVCFabricTarget lock critical: [
				targets do: [ :target | [ target refresh ] on: Error do: [ :error | nil ] ] ]. true ] asAsyncFuture ]
]

{ #category : 'updating' }
BVCFabricCard >> onAddedToSceneGraph [
	super onAddedToSceneGraph.
	(BVCFabricTarget targets anySatisfy: [ :target | target isLocal not ])
		ifTrue: [ self refreshTargets ]
]

{ #category : 'monitoring' }
BVCFabricCard >> recoveryForm: target [
	| form prior review reason |
	review := target failureReview.
	review ifNil: [ ^ self caption: 'Refresh and review the current incident.' ].
	prior := target fabricState.
	form := BrVerticalPane new hExact: 480; vFitContent; padding: (BlInsets all: 12); yourself.
	form addChild: (self caption: ('Recover ' , target name) asRopedText bold);
		addChild: (self caption: ((target console managementSettings at: 'stone') , ' · ' , target definition runtimeName));
		addChild: (self caption: (target health , ' · generation ' , (prior at: 'generation') asString));
		addChild: (self caption: ((review at: 'worker') , ' · PID ' , (review at: 'pid') asString));
		addChild: (self caption: ('Gateway probe · ' , (prior at: 'gateway')));
		addChild: (self caption: 'Stop and restart all services sharing this Gem.').
	reason := self fieldIn: form label: 'Incident review and reason for recovery'.
	form addChild: (self button: 'Confirm recovery' id: #confirmManagement do: [ :button | | explanation |
		explanation := reason text asString.
		button fireEvent: BrDropdownHideWish new.
		self run: 'Recovery' do: [ target recover: review deployment: prior reason: explanation ] ]).
	^ form
]

{ #category : 'actions' }
BVCFabricCard >> refreshTargets [
	self run: 'Reading Fabric status' do: [ | unavailable |
		unavailable := OrderedCollection new.
		BVCFabricTarget lock critical: [ BVCFabricTarget targets do: [ :target |
			[ target refresh ] on: Error do: [ :e | unavailable add: target name ] ] ].
		unavailable ifNotEmpty: [ self error: 'Unavailable Fabric targets: ' , (', ' join: unavailable) ] ]
]

{ #category : 'building' }
BVCFabricCard >> rowFor: target [
	| pane info actions label running |
	pane := BrVerticalPane new hMatchParent; vFitContent; margin: (BlInsets top: 12); yourself.
	info := BrHorizontalPane new hMatchParent; vFitContent; alignCenter; yourself.
	label := (self caption: target name asRopedText bold) hMatchParent.
	info addChild: label; addChild: (self caption: target state).
	target managed ifTrue: [ info addChild: (self caption: ' · ' , target health) ].
	pane addChild: info; addChild: (self caption: target definition label).
	actions := BrHorizontalPane new hMatchParent; vFitContent; alignCenter; yourself.
	actions addChild: ((self caption: target summary) hMatchParent).
	running := target state = 'running'.
	((target state = 'stopped' or: [ running ]) and: [
		(target managed and: [ (#('retire' 'recover') includes: target managementAction) or: [ (target fabricState ifNil: [ Dictionary new ]) at: 'pendingRecovery' ifAbsent: [ false ] ] ]) not ]) ifTrue: [
		actions addChild: (self button: (running ifTrue: [ 'Stop' ] ifFalse: [ 'Start' ])
			id: #toggleFabric do: [ self run: target name do: [
				running ifTrue: [ target stop ] ifFalse: [ target start ]. target refresh ] ]) ].
	target managed ifTrue: [ self addManagementFor: target to: actions ].
	(target isLocal or: [ target managed ]) ifFalse: [
		(#('stopped' 'unconfigured') includes: target state) ifTrue: [
			actions addChild: ((self dropdown: #upload label: 'Deploy reviewed configuration'
				content: [ self deploymentForm: target ]) id: #deployFabric) ] ].
	actions addChild: (self button: 'Details' id: #inspectFabric do: [ :btn | btn phlow spawnObject: target ]).
	^ pane addChild: actions; yourself
]

{ #category : 'actions' }
BVCFabricCard >> run: description do: action [
	busy ifTrue: [ ^ self ].
	busy := true.
	feedback text: description , '…'.
	self withAsyncFutureDo: [ :future |
		future whenSuccess: [ :element :ignored |
			busy := false. feedback text: description , ' complete'. self updateContent ];
		whenError: [ :element :error |
			busy := false. feedback text: 'Action failed. Check the target and refresh.'.
			self updateContent. element phlow spawnObject: error ];
		future: [ action value. true ] asAsyncFuture ]
]

{ #category : 'updating' }
BVCFabricCard >> unsubscribeFromRuntimes [
	"Profiles are managed by their host and never registered as shadow CRRuntimes."
]

{ #category : 'updating' }
BVCFabricCard >> updateContent [
	rows removeChildren.
	BVCFabricTarget targets do: [ :target | rows addChild: (self rowFor: target) ]
]
