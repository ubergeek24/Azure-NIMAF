function Export-NimafNormalized {
 [CmdletBinding()]param([string]$RawJson,[string]$OutputDirectory)
 New-Item -ItemType Directory -Force -Path $OutputDirectory|Out-Null
 $data=@(Get-Content $RawJson -Raw|ConvertFrom-Json -Depth 100)
 $tables=@{Subnets=@();Peerings=@();NSGRules=@();UDRRoutes=@();Delegations=@();ServiceEndpoints=@();FirewallRuleCollections=@();PrivateDNSLinks=@()}
 foreach($r in $data){$p=$r.properties
  switch -Regex ([string]$r.type){
   '^microsoft.network/virtualnetworks$' {
    foreach($s in @($p.subnets|Where-Object {$_})){
     $tables.Subnets+= [pscustomobject]@{ResourceId=$s.id;VNetId=$r.id;Name=$s.name;Prefixes=(@($s.properties.addressPrefixes)+@($s.properties.addressPrefix)|Where-Object {$_}) -join ';';NSGId=$s.properties.networkSecurityGroup.id;RouteTableId=$s.properties.routeTable.id}
     foreach($d in @($s.properties.delegations|Where-Object {$_})){$tables.Delegations += [pscustomobject]@{SubnetId=$s.id;ServiceName=$d.properties.serviceName}}
     foreach($e in @($s.properties.serviceEndpoints|Where-Object {$_})){$tables.ServiceEndpoints += [pscustomobject]@{SubnetId=$s.id;Service=$e.service}}
    }
    foreach($v in @($p.virtualNetworkPeerings|Where-Object {$_})){$tables.Peerings += [pscustomobject]@{ResourceId=$v.id;VNetId=$r.id;RemoteVNetId=$v.properties.remoteVirtualNetwork.id;State=$v.properties.peeringState}}
   }
   '^microsoft.network/networksecuritygroups$' {foreach($s in @($p.securityRules|Where-Object {$_})){$tables.NSGRules += [pscustomobject]@{NSGId=$r.id;Rule=$s.name;Priority=$s.properties.priority;Access=$s.properties.access;Direction=$s.properties.direction;PropertiesJson=($s.properties|ConvertTo-Json -Compress -Depth 60)}}}
   '^microsoft.network/routetables$' {foreach($v in @($p.routes|Where-Object {$_})){$tables.UDRRoutes += [pscustomobject]@{RouteTableId=$r.id;Route=$v.name;Prefix=$v.properties.addressPrefix;NextHop=$v.properties.nextHopType;NextHopIP=$v.properties.nextHopIpAddress}}}
   '^microsoft.network/firewallpolicies/rulecollectiongroups$' {foreach($c in @($p.ruleCollections|Where-Object {$_})){$tables.FirewallRuleCollections += [pscustomobject]@{GroupId=$r.id;Collection=$c.name;RulesJson=($c.rules|ConvertTo-Json -Compress -Depth 80)}}}
   '^microsoft.network/privatednszones$' {foreach($l in @($p.virtualNetworkLinks|Where-Object {$_})){$tables.PrivateDNSLinks += [pscustomobject]@{ZoneId=$r.id;Link=$l.name;VNetId=$l.properties.virtualNetwork.id}}}
  }
 }
 foreach($name in $tables.Keys){$path=Join-Path $OutputDirectory "$name.csv";if(@($tables[$name]).Count){$tables[$name]|Export-Csv $path -NoTypeInformation}else{'NoRows'|Set-Content $path}}
}
Export-ModuleMember -Function Export-NimafNormalized
