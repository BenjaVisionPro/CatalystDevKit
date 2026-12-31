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
BVCFabricExamples >> deploymentHealth [
	<gtExample>
	| sample process roles worker members deployment status |
	roles := #('gateway' 'users' 'inventory').
	process := Dictionary new at: 'state' put: 'running'; at: 'live' put: true;
		at: 'token' put: 'test-launch'; at: 'pid' put: 42; yourself.
	worker := Dictionary new at: 'workerIdentifier' put: 'w'; at: 'process' put: process;
		at: 'services' put: (roles collect: [ :role | Dictionary new at: 'identifier' put: role; yourself ]); yourself.
	members := Dictionary new.
	roles do: [ :role | members at: role put: #('w' 42) ].
	deployment := Dictionary new at: 'installed' put: true; at: 'runtimeId' put: 'r';
		at: 'generation' put: 3; at: 'epoch' put: 3; at: 'gateway' put: 'ok';
		at: 'pendingRecovery' put: false; at: 'claimed' put: true; at: 'members' put: members;
		at: 'configurationVersion' put: 1; at: 'groups' put: { #('runtimeOrchestrator') , roles };
		at: 'reserved' put: 1; at: 'workerLimit' put: 1; yourself.
	sample := Dictionary new at: 'state' put: 'running'; at: 'desiredState' put: 'running';
		at: 'runtimeIdentifier' put: 'r'; at: 'configurationVersion' put: 1;
		at: 'workers' put: { worker }; at: 'fabric' put: deployment; yourself.
	status := [ CFabricDeploymentHealth sample: sample ready: true ].
	self assert: status value equals: 'healthy'.
	deployment at: 'gateway' put: 'not configured'.
	self assert: status value equals: 'unprobed'.
	deployment at: 'gateway' put: 'wrong endpoint'.
	self assert: status value equals: 'probe unavailable'.
	self assert: (sample includesKey: 'review') not.
	deployment at: 'gateway' put: 'refused 403'.
	self assert: status value equals: 'Gateway failed'.
	self assert: ((sample at: 'review') at: 'kind') equals: 'gateway'.
	process at: 'state' put: 'exited'; at: 'live' put: false.
	self assert: status value equals: 'worker exited'.
	self assert: ((sample at: 'review') at: 'kind') equals: 'worker'.
	process removeKey: 'token'.
	self assert: status value equals: 'worker exited'.
	self assert: (sample includesKey: 'review') not.
	process at: 'state' put: 'unknown'.
	self assert: status value equals: 'degraded'.
	members at: 'gateway' put: #('w' 43).
	self assert: status value equals: 'ownership mismatch'.
	deployment at: 'epoch' put: 4.
	self assert: status value equals: 'placement incomplete'.
	deployment at: 'pendingRecovery' put: true.
	self assert: status value equals: 'inspection required'.
	self assert: (sample includesKey: 'review') not.
	^ sample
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
BVCFabricExamples >> editorActivity [
	<gtExample>
	| activity |
	activity := BVCFabricActivity new.
	self assert: activity isActive not.
	[ activity beginEditorActivity.
	self assert: activity isActive equals: Smalltalk os isMacOS ]
		ensure: [ activity endEditorActivity ].
	activity endEditorActivity.
	self assert: activity isActive not.
	^ activity
]

{ #category : 'examples' }
BVCFabricExamples >> editorProgress [
	<gtExample>
	<noTest>
	| target settings host gateway |
	target := BVCFabricTarget targets detect: [ :each | each name = 'DevTesting' ].
	settings := BVCFabricTarget settings.
	host := (BVCFabricLocalHost on: CFabricInstallation new)
		configureFor: target settings: settings; yourself.
	gateway := host instVarNamed: 'gatewayConfiguration'.
	self assert: gateway readinessEnabled.
	self assert: gateway nativeProtocolVersion equals: 2.
	self assert: gateway idleMillis > 0.
	self assert: gateway allowedOperations equals: CFabricEditorContract operations.
	self assert: gateway applicationClass equals: BVCFabricGateway.
	^ target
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
BVCFabricExamples >> plotCheckpointSafety [
	"Exercise cutover, stale writers, interruption and corrupt input in a disposable profile."

	<gtExample>
	<noTest>
	| profile profileName files partitions devices key grid open store other token file previous pending |
	profileName := 'PlotCheck-' , UUID new asString36.
	profile := BVCFabricTarget new
			initializeFrom: (Dictionary new
					at: 'kind' put: 'GT';
					at: 'name' put: profileName;
					yourself).
	files := {profile storeFile.
			profile storeFile withExtension: 'pending'.
			profile storeFile withExtension: 'previous'}.
	(files anySatisfy: [ :f | f exists ])
		ifTrue: [ self error: 'Test path already exists' ].

	[ grid := BVCArchitectPlanetGridTest new referenceGrid.
	key := {'editor-ada'.
			CFabricFirstPlanet device.
			#plotsV1}.
	devices := Dictionary new.
	devices
		at: key
		put: {1.
				key first: 2.
				8.
				STON toString: (BVCArchitectPlotMap on: grid)}.

	devices at: (key first: 2) put: #(0).
	partitions := Dictionary new.
	profile definition services
		do: [ :s | partitions at: s asString put: Dictionary new ].
	(partitions at: 'inventory') at: CFabricEditorContract storeKey put: devices.
	open := [ profile
			bindPlots: BVCArchitectPlotStore new
			partitions: partitions
			world: (key first: 2)
			grid: grid
			clock: nil
			sessions: nil
			create: false
			active: [ true ] ].
	store := open value.
	token := (devices at: key) second.
	file := profile plotFile: token.
	files := files
			, {file.
					file withExtension: 'previous'.
					file withExtension: 'pending'}.

	self assert: store revision = 8.
	other := open value.
	store
		write: [ :m |
			m
				found: 'a'
				named: 'Base'
				owner: 'Ada'
				beacon: 'w'
				at: grid coreAddress ].
	self
		should: [ other
				write: [ :m |
					m
						found: 'x'
						named: 'Other'
						owner: 'Grace'
						beacon: 'b'
						at: grid coreAddress ] ]
		raise: Error.
	self assert: open value revision = 9.
	previous := file withExtension: 'previous'.
	pending := file withExtension: 'pending'.
	previous ensureDelete.
	file copy moveTo: previous.
	pending writeStreamDo: [ :out | out nextPutAll: 'incomplete' ].
	self assert: open value revision = 9.
	store
		write: [ :m |
			m
				addBeacon: 'two'
				at: grid coreAddress
				in: 'a' ].
	self assert: open value revision = 10.
	file
		writeStreamDo: [ :out |
			out truncate.
			out nextPutAll: (String new: profile plotFileLimit + 1 withAll: $a) ].
	self should: [ open value ] raise: Error.
	file
		writeStreamDo: [ :out |
			out truncate.
			out nextPutAll: 'broken' ].
	self should: [ open value ] raise: Error.
	file ensureDelete.
	self should: [ open value ] raise: Error.
	^ true ] ensure: [ files do: [ :f | f ensureDelete ] ]
]

{ #category : 'benchmarking' }
BVCFabricExamples >> plotCheckpointWidth: n applications: count [
	"Measured on a disposable profile. Seed membership directly to keep construction time out of the samples."

	| profile profileName files partitions devices grid key map a area plots open store file token original saves loads |
	profileName := 'PlotCheck-' , UUID new asString36.
	profile := BVCFabricTarget new
			initializeFrom: (Dictionary new
					at: 'kind' put: 'GT';
					at: 'name' put: profileName;
					yourself).
	files := {profile storeFile.
			profile storeFile withExtension: 'pending'.
			profile storeFile withExtension: 'previous'}.
	(files anySatisfy: [ :f | f exists ])
		ifTrue: [ self error: 'Test path already exists' ].

	[ grid := BVCArchitectPlanetGridTest new referenceGrid.
	key := {'editor-ada'.
			CFabricFirstPlanet device.
			#plotsV1}.
	map := BVCArchitectPlotMap on: grid.
	a := grid
			addressAtFace: #px
			course: 1324
			u: 0
			v: 0.
	map
		found: 'city'
		named: 'City'
		owner: 'jupiter-player'
		beacon: 'b'
		at: a.
	plots := map instVarNamed: 'byPlot'.
	area := map areaAt: a.
	0
		to: n - 1
		do: [ :i |
			0
				to: n - 1
				do: [ :j |
					plots
						at: (grid
								addressAtFace: #px
								course: 1324
								u: i * 8
								v: j * 8)
						put: area ] ].
	1
		to: count
		do: [ :i |
			| id |
			id := i asString.
			self
				assert: (map
						propose: (grid
								addressAtFace: #px
								course: 1324
								u: n * 8
								v: 0)
						found: id
						named: id
						beacon: id
						as: id
						by: id) = #draft.
			self assert: (map submit: id by: id) = #pending ].
	devices := Dictionary new
			at: key
				put: {1.
						key first: 2.
						1.
						map checkpointText};
			yourself.

	devices at: (key first: 2) put: #(0).
	partitions := Dictionary new.
	profile definition services
		do: [ :s | partitions at: s asString put: Dictionary new ].
	(partitions at: 'inventory') at: CFabricEditorContract storeKey put: devices.
	open := [ profile
			bindPlots: BVCArchitectPlotStore new
			partitions: partitions
			world: (key first: 2)
			grid: grid
			clock: nil
			sessions: nil
			create: false
			active: [ true ] ].
	store := open value.
	token := (devices at: key) second.
	file := profile plotFile: token.
	files := files
			, {file.
					file withExtension: 'previous'.
					file withExtension: 'pending'}.
	original := profile storeFile contents.
	saves := OrderedCollection new.
	loads := OrderedCollection new.
	1
		to: 6
		do: [ :i |
			| saving loading |
			saving := [ store
					write: [ :m |
						m
							setPermission: #connect
							for: 'other'
							to: (i odd ifTrue: [ #allow ] ifFalse: [ #ask ])
							in: 'city'
							by: 'jupiter-player' ] ] timeToRun.
			loading := [ store := open value ] timeToRun.
			self assert: store revision = (i + 1).
			i > 1
				ifTrue: [ saves add: saving asMicroseconds.
					loads add: loading asMicroseconds ] ].
	self assert: original = profile storeFile contents.
	self assert: (profile storeFile withExtension: 'previous') exists not.
	self assert: (store read: [ :m | (m plotsIn: 'city') size ]) = n squared.
	^ {n squared.
		count.
		file size.
		saves asArray.
		loads asArray} ] ensure: [ files do: [ :f | f ensureDelete ] ]
]

{ #category : 'examples' }
BVCFabricExamples >> plotRecovery [
	"Isolated GT profile and verified test account. No active player data or connections."

	<gtExample>
	<noTest>
	| profile profileName files partitions reopen gateway dispatcher user login logout grid world devices store events plotFile |
	profileName := 'PlotCheck-' , UUID new asString36.
	profile := BVCFabricTarget new
			initializeFrom: (Dictionary new
					at: 'kind' put: 'GT';
					at: 'name' put: profileName;
					yourself).
	files := {profile storeFile.
			profile storeFile withExtension: 'pending'.
			profile storeFile withExtension: 'previous'}.
	(files anySatisfy: [ :f | f exists ])
		ifTrue: [ self error: 'Test path already exists' ].
	[ dispatcher := CFabricDispatcher new
			initializePath: (CCQuicRequest new
					operation: 201;
					yourself)
			send: nil
			receive: nil
			capacity: 1
			timeoutMillis: 500.
	user := CUUser new
			userIdentifier: 'editor-ada';
			yourself.
	gateway := BVCFabricGateway new
			bind: {dispatcher}
			verifyWith: [ :proof :id | user ].
	login := [ :conn |
		(gateway
			execute: (CCQuicRequest new
					operation: 101;
					connectionIdentifier: conn;
					body: (ByteArray new: 64 withAll: 97);
					yourself)
			using: nil) response second ].
	logout := [ :conn |
		(gateway
			execute: (CCQuicRequest new
					operation: 102;
					connectionIdentifier: conn;
					body: #[];
					yourself)
			using: nil) response second ].
	grid := BVCArchitectPlanetGridTest new referenceGrid.
	world := {'editor-ada'.
			CFabricFirstPlanet device}.
	partitions := Dictionary new.
	profile definition services
		do: [ :service | partitions at: service asString put: Dictionary new ].
	devices := Dictionary new.
	(partitions at: 'inventory') at: CFabricEditorContract storeKey put: devices.
	devices at: world put: #(0).
	events := OrderedCollection new.
	store := gateway
			openPlots: BVCArchitectPlotStore new
			profile: profile
			partitions: partitions
			world: world
			grid: grid
			clock: nil
			create: true
			active: [ true ]
			receive: [ :id :event :details |
				events
					add: {id.
							event} ].
	plotFile := profile plotFile: (devices at: (world copyWith: #plotsV1)) second.
	files := files
			, {plotFile.
					plotFile withExtension: 'previous'.
					plotFile withExtension: 'pending'}.
	store
		write: [ :m |
			m
				found: 'a'
				named: 'Base'
				owner: 'editor-ada'
				beacon: 'b'
				at: grid coreAddress.
			m
				propose: (grid
						addressAtFace: #px
						course: 4
						u: 0
						v: 0)
				found: 'j'
				named: 'Hill'
				beacon: 'j'
				as: 'r'
				by: 'jupiter-player'.
			m submit: 'r' by: 'jupiter-player' ].
	reopen := [ partitions := profile readCheckpoint.
		devices := (partitions at: 'inventory') at: CFabricEditorContract storeKey.
		gateway := BVCFabricGateway new
				bind: {dispatcher}
				verifyWith: [ :proof :id | user ].
		store := gateway
				openPlots: BVCArchitectPlotStore new
				profile: profile
				partitions: partitions
				world: world
				grid: grid
				clock: nil
				create: false
				active: [ true ]
				receive: [ :id :event :details |
					events
						add: {id.
								event} ] ].
	self assert: (login value: 1) = 0.
	self assert: (logout value: 1) = 0.
	reopen value.
	self assert: (login value: 2) = 0.
	self assert: events size = 2.
	self assert: events first last = events last last.
	self assert: (gateway acknowledgePlotNotice: events last last on: 2).
	self assert: (logout value: 2) = 0.
	reopen value.
	self assert: (login value: 3) = 0.
	self assert: events size = 2.
	self
		assert: (store
				write: [ :m |
					m
						respond: #approve
						to: 'r'
						by: 'editor-ada' ]) = #approved.
	self assert: events last last = #('r' approved 'editor-ada').
	reopen value.
	self assert: (store read: [ :m | m statusOf: 'r' ]) = #approved.
	^ events asArray ]
		ensure: [ dispatcher ifNotNil: [ dispatcher close ].
			files do: [ :f | f ensureDelete ] ]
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
