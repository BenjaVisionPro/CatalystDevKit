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

{ #category : 'plotting' }
BVCFabricExamples >> plotBeacon [
    <gtExample>
    <noTest>
    | actor device world store session service call result id root devices view placement |
actor:='editor-grace'.
device:=CFabricFirstPlanet device.
world:={actor. device}.
devices:=Dictionary new.
id := '11111111111111111111111111111111'.
root := STONJSON fromString:'{"format":8,"accessFormat":5,"players":{"editor-grace":{"issued":10,"kits":[["11111111111111111111111111111111","Beacon",1,false]]}},"devices":{},"cuts":[],"loose":{}}'.
devices at:world put:{1. STONJSON toString:root. ''}.
devices at:(world copyWith:#landformV2) put: CFabricLandform new.
devices at:(world copyWith:#buildingsV1) put:CPlacedBlockStore new.
view:=CFabricEditorStore new bind: CIInventorySnapshotStore new player:actor subject:actor devices:devices.
session := {Dictionary new at: world put: 'lease'; yourself. Dictionary new}.
service := CFabricEditorService new bind: view session: session.
placement:=STONJSON fromString:'{"definition":"Beacon","owner":"editor-grace","capacity":1,"globalAccess":0,"grants":{},"blocksOnly":false,"position":"X=0.000 Y=0.000 Z=132555.123","rotation":"X=0 Y=0 Z=0 W=1","grid":"planet","cell":[4,1325,1024,1024]}'.
call := [:kit :rev | service planetReply: (STONJSON toString:{device. 'lease'. rev. '12345678901234567890123456789012'. 'place-beacon-v1'. {kit.placement.'Home'}}) utf8Encoded owner:actor session:session].
self assert: (view hasPlotRecordFor:actor) not.
result := call value:id value:1.
store := view plotRecordFor:actor.
self assert:store revision=1.
    self assert: result second = 0.
    self assert: (call value:id value:1) second = 0.
    self assert: (call value:'22222222222222222222222222222222' value:2) second = 403.
    self assert: (devices at:world) first = 2.
    self assert: (service storageReply:119 fields:{device.'lease'.2.id.STONJSON toString:root} forVerifiedUser:actor) last = 409.
    self assert: (devices at:world) first = 2.
    result := service planetReply:(STONJSON toString:{device.'lease'.1.id.'plot-beacon-v1'.{id.255}}) utf8Encoded owner:actor session:session.
    self assert:(STONJSON fromString:result first utf8Decoded) = #(2 'Home' 255 1).
    self assert:(service planetReply:(STONJSON toString:{device.'lease'.1.id.'plot-beacon-v1'.{id.1}}) utf8Encoded owner:actor session:session) last = 409.
    call := [:kind :rev | service planetReply:(STONJSON toString:{device.'lease'.rev.id.kind.
        kind='remove-beacon-v1' ifTrue:[{id.id.2}] ifFalse:[{id.id}]}) utf8Encoded owner:actor session:session].
    self assert:(call value:'remove-beacon-v1' value:2) second = 0.
    self assert:(store read:[:map|(map areaForBeacon:id) isNil]).
    self assert:(call value:'collect-beacon-v1' value:3) second = 0.
    self assert:(call value:'collect-beacon-v1' value:4) second = 403.
    self assert:(STONJSON fromString:(devices at:world) second) = root.
    ^ true
]

{ #category : 'plotting' }
BVCFabricExamples >> plotBeaconPermissions [
    <gtExample>
    <noTest>
    | actor device world store session service call result id root devices view member placement |
actor:='editor-grace'.
device:=CFabricFirstPlanet device.
world:={actor. device}.
devices:=Dictionary new.
id := '11111111111111111111111111111111'.
root := STONJSON fromString:'{"format":8,"accessFormat":5,"players":{"editor-grace":{"issued":10,"kits":[["11111111111111111111111111111111","Beacon",1,false]]}},"devices":{},"cuts":[],"loose":{}}'.
devices at:world put:{1. STONJSON toString:root. ''}.
devices at:(world copyWith:#landformV2) put: CFabricLandform new.
devices at:(world copyWith:#buildingsV1) put:CPlacedBlockStore new.
view:=CFabricEditorStore new bind: CIInventorySnapshotStore new player:actor subject:actor devices:devices.
session := {Dictionary new at: world put: 'lease'; yourself. Dictionary new}.
service := CFabricEditorService new bind: view session: session.
placement:=STONJSON fromString:'{"definition":"Beacon","owner":"editor-grace","capacity":1,"globalAccess":0,"grants":{},"blocksOnly":false,"position":"X=0.000 Y=0.000 Z=132555.123","rotation":"X=0 Y=0 Z=0 W=1","grid":"planet","cell":[4,1325,1024,1024]}'.
call := [:kit :rev | service planetReply: (STONJSON toString:{device. 'lease'. rev. '12345678901234567890123456789012'. 'place-beacon-v1'. {kit.placement.'Home'}}) utf8Encoded owner:actor session:session].
self assert: (view hasPlotRecordFor:actor) not.
result := call value:id value:1.
store := view plotRecordFor:actor.
self assert:store revision=1.
    self assert:result second=0.
    call := [:args :rev|service planetReply:(STONJSON toString:{device.'lease'.rev.id.'plot-permissions-v1'.args}) utf8Encoded owner:actor session:session].
    result:=call value:{id.#('Ada').''.'manage'.'allow'} value:1.
    self assert:result second=400.
    self assert:store revision=1.
    result:=call value:{id.#('Ada').'Ada'.'manage'.'allow'} value:1.
    self assert:result second=0.
    self assert:(call value:{id.#('Ada').'Ada'.'manage'.'deny'} value:1) second=409.
    result:=call value:{id.#()} value:0.
    self assert:((STONJSON fromString:result first utf8Decoded) second includes:#('Ada' 'manage' 'allow' 'allow')).
    result:=service planetReply:(STONJSON toString:{device.'lease'.2.id.'remove-beacon-v1'.{id.id.2.'Ada'}}) utf8Encoded owner:actor session:session.
    self assert:result second=403.
    self assert:store revision=2.
    self assert:(devices at:world) first=2.
    member := CFabricEditorService new bind: (CFabricEditorStore new bind: CIInventorySnapshotStore new player:'Ada' subject:'Ada' devices:devices) session:session.
    self assert:(member beaconPermissions:{device.'lease'.2.id.'plot-permissions-v1'.{id.#()}} from:store subject:'Ada') second=403.
    self assert:(member beaconReply:{device.'lease'.2.id.'plot-beacon-v1'.{id.42}} from:store subject:'Ada') second=0.
    self assert:(call value:{id.#().'Ada'.'manage'.'inherit'} value:3) second=0.
    self assert:(member beaconReply:{device.'lease'.4.id.'plot-beacon-v1'.{id.55}} from:store subject:'Ada') second=403.
    self assert:(call value:{id.#().'Ada'.'build'.'allow'} value:4) second=403.
    ^ true
]

{ #category : 'plotting' }
BVCFabricExamples >> plotEditPermissions [
    <gtExample>
    <noTest>
    | actor device world devices grid writer view session service regions call allow entry id block check terrain mounted |
    actor := 'editor-grace'.
    device := CFabricFirstPlanet device.
    world := {actor. device}.
    devices := Dictionary new.
    devices at: world put: {1. '{"format":8,"players":{"editor-grace":{}},"devices":{}}'. ''}.
    devices at: (world copyWith: #landformV2) put: CFabricLandform new.
    regions := CPlacedBlockStore new.
    devices at: (world copyWith: #buildingsV1) put: regions.
    grid := BVCArchitectPlanetGrid planet: 'FirstPlanet' version: 1 coreRadiusMeters: 1.
    writer := CFabricPlotRecord new world: world grid: grid.
    devices at: (world copyWith: #plotsV1) put: writer.
    writer apply: [ :map :owner |
        self assert: (map found: 'home' named: 'Home' owner: 'editor-ada' beacon: 'one'
            at: (map surveyAddress: #(4 1327 899 1203))) isAllowed ] by: actor grid: grid.
    view := CFabricEditorStore new bind: CIInventorySnapshotStore new player: actor subject: actor devices: devices.
    view replaceRows: {
        CIInventoryBuildingStackSummary stack: 'glass' definition: 'GlassPane' name: 'Glass' count: 3.
        CIInventoryBuildingStackSummary stack: 'stone' definition: 'GraniteBlock' name: 'Stone' count: 3} forOwner: actor.
    session := {Dictionary new at: world put: 'lease'; yourself. Dictionary new}.
    service := CFabricEditorService new bind: view session: session.
    allow := [ :action :rule | writer apply: [ :map :owner |
        self assert: (map setPermission: action for: actor to: rule in: 'home' by: 'editor-ada') isAllowed ] by: actor grid: grid ].
    call := [ :kind :args :revision |
        (service planetReply: (STONJSON toString: {device. 'lease'. revision. '11111111111111111111111111111111'. kind. args})
            utf8Encoded owner: actor session: session) last ].
    "A one-slot window on the planet grid."
    #( #(1326 1203) #(1328 1203) #(1327 1202) #(1327 1204) ) withIndexDo: [ :pair :index |
        regions append: {{4. pair first. 899. pair second. 'GraniteBlock'. '0000000200000000000000000000000', index asString}}
            definitions: Dictionary new fit: nil revision: 1 ].
    id := '55555555555555555555555555555555'.
    entry := {'glass'. 3. {4. 1327. 899. 1203. 'GlassPane'. id}. 0. 500. #(). 1}.
    block := #('stone' 3 #(4 1327 900 1203 'GraniteBlock' '66666666666666666666666666666666')).
    self assert: (call value: 'place' value: block value: 1) = 403.
    self assert: (call value: 'place-batch-v1' value: {#('stone' 3 #(4 1327 920 1203 'GraniteBlock' '77777777777777777777777777777777')). block} value: 1) = 403.
    allow value: #fixtures value: #allow.
    self assert: (call value: 'place-pane-v1' value: entry value: 1) = 403.
    allow value: #fixtures value: #deny.
    allow value: #build value: #allow.
    self assert: (call value: 'place-pane-v1' value: entry value: 1) = 403.
    self assert: regions size = 4.
    self assert: ((view allRowsForOwner: actor) allSatisfy: [ :row | row count = 3 ]).
    self assert: (call value: 'place' value: block value: 1) = 0.
    allow value: #fixtures value: #allow.
    self assert: (call value: 'place-pane-v1' value: entry value: 2) = 0.
    allow value: #build value: #deny.
    self assert: (call value: 'place-pane-v1' value: entry value: 2) = 0.
    self assert: regions size = 6.
    self assert: ((view allRowsForOwner: actor) allSatisfy: [ :row | row count = 2 ]).
    self assert: (service allowsEdit: 'cut-blocks-v1' data: {{id}} by: actor owner: actor regions: regions) not.
    "A safe pose cannot authorize cleanup samples in Ada's area."
    terrain := {'CL1/33/1024/12.5/X=0.000 Y=0.000 Z=0.000/X=0.000000000 Y=0.000000000 Z=0.000000000 W=1.000000000'.
        { {'cut'. id. #(0 0 100 0 0 0 1 1 1 1). {#(#(-40 56 324 20) #(63 -1))}} }}.
    check := [ :kind :data | service allowsEdit: kind data: data by: actor owner: actor regions: regions ].
    self assert: (check value: 'landform' value: terrain) not.
    allow value: #mine value: #allow.
    self assert: (check value: 'landform' value: terrain).
    self assert: (check value: 'landform' value: {'unknown'. terrain second}) not.
    "Mounted sphere with a core slot. Its centre is on the planet, outside the planetary core."
    mounted := #('stone' 2 #(0 0 0 0 'GraniteBlock' '88888888888888888888888888888888' '99999999999999999999999999999999')
        #('planet' '' 'sphere' #(-157848285 227580459 1298286295 0 0 0 1000000000000) 0 0 0 false)).
    self assert: (check value: 'place-grid-v1' value: mounted) not.
    allow value: #build value: #allow.
    self assert: (check value: 'place-grid-v1' value: mounted).
    allow value: #build value: #deny.
    writer read: [ :map | | pocket |
        pocket := #('pocket-door-v1' 0 500 #(#(4 1327 899 1208)) #() 0).
        self assert: (map allows: #fixtures by: actor at: (map surveyAddress: pocket fourth first)).
        self assert: (regions allowsFit: pocket action: #fixtures by: actor plots: map) not ].
    devices at: (world copyWith: #plotsV1) put: #(#plotFileV1).
    self assert: (service allowsEdit: 'place' data: block by: actor owner: actor regions: regions) not.
    ^ true
]

{ #category : 'plotting' }
BVCFabricExamples >> plotOnlineAnswers [
    <gtExample>
    <noTest>
    | actor device world devices view store grid session service call result |
actor := 'Jupiter'.
device := CFabricFirstPlanet device.
world := {actor. device}.
grid := BVCArchitectPlanetGrid planet: 'FirstPlanet' version: 1 coreRadiusMeters: 1.
devices := Dictionary new at:world put:#(1); yourself.
view := CFabricEditorStore new bind: CIInventorySnapshotStore new player:actor subject:actor devices:devices.
store := CFabricPlotRecord new world: world grid: grid.
    devices at: (world copyWith: #plotsV1) put: store.
store apply: [:map :owner |
 map found: 'west' named: 'West' owner: actor beacon: 'one' at: (map surveyAddress: #(4 1325 800 800)).
 map found: 'east' named: 'East' owner: 'Grace' beacon: 'two' at: (map surveyAddress: #(4 1325 816 800))] by: actor grid:grid.
session := {Dictionary new at: world put: 'lease'; yourself. Dictionary new}.
service := CFabricEditorService new bind: view session: session.
store apply: [:map :owner | map surveyEdit: (map surveyAddress:#(4 1325 808 800)) standing:(map surveyAddress:#(4 1325 816 800))
    by:'Grace' adding:true area:'east' request:'test'] by:actor grid:grid.
call := [:args :rev |
    service planetReply: (STONJSON toString:{device. 'lease'. rev. '12345678901234567890123456789012'. 'plot-notice-v1'. args}) utf8Encoded owner:actor session:session].
result := call value:#() value:0.

    self assert: (STONJSON fromString: result first utf8Decoded) second first third = 'Grace'.
    self assert: (call value: #('test' 'pending' 'deny') value: 1) second = 409.
    result := call value: #('test' 'pending' 'allow') value: 2.
    self assert: (STONJSON fromString: result first utf8Decoded) second first second = 'approved'.
    self assert: (store read: [:map | ((map areaNamedById: 'west') permissionFor: 'Grace' action: #connect) = #allow]).
    self assert: (store read: [:map | ((map areaNamedById: 'west') permissionFor: 'Grace' action: #reserve) = #ask]).
    result := call value: #('test' 'approved' 'ack') value: 3.
    self assert: (STONJSON fromString: result first utf8Decoded) second isEmpty.
    ^ true
]

{ #category : 'examples' }
BVCFabricExamples >> plotRecovery [
	"Isolated GT profile and verified test account. No active player data or connections."

	<gtExample>
	<noTest>
	| profile profileName files partitions restored world devices record actor view session service call result id root placement device |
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
	[ partitions := Dictionary new.
	profile definition services do: [:each | partitions at: each asString put: Dictionary new].

actor:='editor-grace'.
device:=CFabricFirstPlanet device.
world:={actor. device}.
devices:=Dictionary new.
id := '11111111111111111111111111111111'.
root := STONJSON fromString:'{"format":8,"accessFormat":5,"players":{"editor-grace":{"issued":10,"kits":[["11111111111111111111111111111111","Beacon",1,false]]}},"devices":{},"cuts":[],"loose":{}}'.
devices at:world put:{1. STONJSON toString:root. ''}.
devices at:(world copyWith:#landformV2) put: CFabricLandform new.
devices at:(world copyWith:#buildingsV1) put:CPlacedBlockStore new.
view:=CFabricEditorStore new bind: CIInventorySnapshotStore new player:actor subject:actor devices:devices.
session := {Dictionary new at: world put: 'lease'; yourself. Dictionary new}.
service := CFabricEditorService new bind: view session: session.
placement:=STONJSON fromString:'{"definition":"Beacon","owner":"editor-grace","capacity":1,"globalAccess":0,"grants":{},"blocksOnly":false,"position":"X=0.000 Y=0.000 Z=132555.123","rotation":"X=0 Y=0 Z=0 W=1","grid":"planet","cell":[4,1325,1024,1024]}'.
call := [:kit :rev | service planetReply: (STONJSON toString:{device. 'lease'. rev. '12345678901234567890123456789012'. 'place-beacon-v1'. {kit.placement.'Home'}}) utf8Encoded owner:actor session:session].
self assert: (view hasPlotRecordFor:actor) not.
result := call value:id value:1.
record := view plotRecordFor:actor.
self assert:record revision=1.
    self assert: result second = 0.

	self assert: result last = 0.
	self assert: (files noneSatisfy: #exists).
	(partitions at: 'inventory') at: CFabricEditorContract storeKey put: devices.
	profile checkpoint: partitions.
	restored := (profile readCheckpoint at:'inventory') at: CFabricEditorContract storeKey.
	self assert: (restored at:world) = (devices at:world).
	self assert: ((restored at:(world copyWith:#plotsV1)) includesBeacon:id ownedBy:actor).
	self assert: (restored at:(world copyWith:#plotsV1)) revision = 1.
	(devices at:world) at:2 put:(STONJSON toString:root).
	self should: [profile restorePlotsIn: partitions] raise: Error.
	^ true ] ensure: [files do: [:f | f ensureDelete]]
]

{ #category : 'plotting' }
BVCFabricExamples >> plotSurvey [
    <gtExample>
    <noTest>
    | actor device world devices view store grid session service call result |
actor := 'Jupiter'.
device := CFabricFirstPlanet device.
world := {actor. device}.
grid := BVCArchitectPlanetGrid planet: 'FirstPlanet' version: 1 coreRadiusMeters: 1.
devices := Dictionary new at:world put:#(1); yourself.
view := CFabricEditorStore new bind: CIInventorySnapshotStore new player:actor subject:actor devices:devices.
store := CFabricPlotRecord new world: world grid: grid.
    devices at: (world copyWith: #plotsV1) put: store.
store apply: [:map :owner |
 map found: 'west' named: 'West' owner: actor beacon: 'one' at: (map surveyAddress: #(4 1325 800 800)).
 map found: 'east' named: 'East' owner: actor beacon: 'two' at: (map surveyAddress: #(4 1325 816 800))] by: actor grid:grid.
session := {Dictionary new at: world put: 'lease'; yourself. Dictionary new}.
service := CFabricEditorService new bind: view session: session.
call := [:kind :rev :name :mode |
 service planetReply: (STONJSON toString: {device. 'lease'. rev. '12345678901234567890123456789012'. kind.
    {mode. #(4 1325 808 800). #(4 1325 816 800). name}}) utf8Encoded owner: actor session: session].
result := call value: 'plot-survey-v1' value: 0 value: '' value: 'add'.

    self assert: (STONJSON fromString: result first utf8Decoded) third first = 'east'.
    result := call value: 'plot-edit-v1' value: 1 value: 'east' value: 'add'.
    self assert: (STONJSON fromString: result first utf8Decoded) third last size = 3.
    self assert: (call value: 'plot-edit-v1' value: 1 value: 'east' value: 'add') second = 409.
    result := call value: 'plot-edit-v1' value: 2 value: 'east' value: 'remove'.
    self assert: (STONJSON fromString: result first utf8Decoded) third last size = 2.
    session first removeKey: world.
    self assert: (call value: 'plot-survey-v1' value: 0 value: '' value: 'add') second = 409.
    ^ true
]

{ #category : 'examples' }
BVCFabricExamples >> plotTransactions [
	<gtExample>
	| actor device world devices id root session placement inventory send prior receipt slot record payload |
actor:='editor-grace'.
device:=CFabricFirstPlanet device.
world:={actor. device}.
devices:=Dictionary new.
id := '11111111111111111111111111111111'.
root := STONJSON fromString:'{"format":8,"accessFormat":5,"players":{"editor-grace":{"issued":10,"kits":[["11111111111111111111111111111111","Beacon",1,false]]}},"devices":{},"cuts":[],"loose":{}}'.
devices at:world put:{1. STONJSON toString:root. ''}.
devices at:(world copyWith:#landformV2) put: CFabricLandform new.
devices at:(world copyWith:#buildingsV1) put:CPlacedBlockStore new.

session := {Dictionary new at: world put: 'lease'; yourself. Dictionary new}.

placement:=STONJSON fromString:'{"definition":"Beacon","owner":"editor-grace","capacity":1,"globalAccess":0,"grants":{},"blocksOnly":false,"position":"X=0.000 Y=0.000 Z=132555.123","rotation":"X=0 Y=0 Z=0 W=1","grid":"planet","cell":[4,1325,1024,1024]}'.

	slot := world copyWith: #plotsV1.
	inventory := CFabricPlayerInventory new initializeEmpty: actor.
	send := [:kind :version :args |
		inventory editor: 124 bytes: (STONJSON toString:{device. 'lease'. version. id. kind. args}) utf8Encoded
			subject: actor devices: devices session: session].
	payload := {id. placement. 'Home'}.
	prior := devices at: world.
	"Force a receipt collision at saveStorage: after the map has accepted the change."
	receipt := {1. id. 'place-beacon-v1'. payload}.
	devices at: world put: {1. prior second. receipt}.
	self assert: (send value:'place-beacon-v1' value:1 value:payload) first = 409.
	self assert: (devices includesKey: slot) not.
	self assert: (devices at:world) second = prior second.
	devices at: world put: prior.
	2 timesRepeat: [ self assert: (send value:'place-beacon-v1' value:1 value:payload) first = 0 ].
	record := devices at:slot.
	self assert: record revision = 1.
	self assert: (record includesBeacon:id ownedBy:actor).
	prior := devices at: world.
	self assert: prior first = 2.
	payload := {id. id. 1}.
	receipt := {2. id. 'remove-beacon-v1'. payload}.
	devices at: world put: {2. prior second. receipt}.
	self assert: (send value:'remove-beacon-v1' value:2 value:payload) first = 409.
	self assert: (record includesBeacon:id ownedBy:actor).
	self assert: record revision = 1.
	self assert: (devices at:world) second = prior second.
	self assert: (devices at:(world copyWith:#manualDrops)) isEmpty.
	devices at:world put:prior.
	2 timesRepeat: [self assert: (send value:'remove-beacon-v1' value:2 value:payload) first = 0].
	self assert: (devices at:world) first = 3.
	self assert: (devices at:(world copyWith:#manualDrops)) size = 1.
	self assert: record revision = 2.
	self assert: (record includesBeacon:id ownedBy:actor) not.
	^ true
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
