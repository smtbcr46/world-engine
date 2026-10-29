// Run with the work tree's tsx loader; imports are read-only.
import fs from 'node:fs';
import {pathToFileURL} from 'node:url';
const load=rel=>import(pathToFileURL(process.cwd()+'/src/'+rel));
const {diversityScene}=await load('streetscape/diversity-pilot.ts');
const {architecturalScene}=await load('streetscape/pilot.ts');
const {parcelLayout}=await load('streetscape/layout.ts');
const {placementCandidates}=await load('streetscape/placement.ts');
const {NEW_ARCHITECTURE}=await load('assets/architectural-metadata.ts');
const {within}=await load('planning/urban.ts');
const {footprint}=await load('planning/placement.ts');
const {closestRoadPoint}=await load('planning/geometry.ts');
const s=diversityScene(), newIds=Object.keys(NEW_ARCHITECTURE);
const buildings=s.objects.filter(o=>newIds.includes(o.properties.assetId));
const layouts=buildings.map(o=>{
 const parcel=s.planning.parcels.find(q=>q.buildingId===o.id),layout=parcelLayout(s,o);
 if(!parcel||!layout||!within(footprint(o),parcel.polygon))throw Error('Invalid real parcel layout');
 const road=s.planning.segments.find(r=>r.id===parcel.frontage),curb=closestRoadPoint(s.planning,road,layout.end);
 if(Math.abs(curb.distance-(road.width/2+road.sidewalk-.08))>1e-6)throw Error('Curb endpoint misaligned');
 return {object:o,parcel,block:s.planning.urban.blocks.find(b=>b.parcelIds.includes(parcel.id)).id,layout,curbDistance:curb.distance,candidates:placementCandidates(s,parcel,o)};
});
if(new Set(buildings.map(o=>o.properties.assetId)).size!==2)throw Error('Missing family');
fs.writeFileSync(process.env.WE_EVIDENCE+'/expected.json',JSON.stringify({diversity:s,legacy:architecturalScene(),metadata:NEW_ARCHITECTURE,layouts},null,2));
