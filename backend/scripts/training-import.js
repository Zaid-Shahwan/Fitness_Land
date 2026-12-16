'use strict';
// Default is an offline plan. No Admin SDK initialization or remote reads.
const {createHash}=require('node:crypto');
const {bases}=require('../services/training/library');
const args=process.argv.slice(2);
const collections={exercises:'trainingExercises',equipment:'trainingEquipment',templates:'trainingTemplates'};
const documents=Object.entries(bases).flatMap(([kind,map])=>[...map].map(([id,value])=>({path:`${collections[kind]}/${id}`,value:{...value,custom:false}})));
const digest=createHash('sha256').update(JSON.stringify(documents)).digest('hex');
async function main(){
 if(!args.includes('--apply')){
  console.log(JSON.stringify({mode:'offline-preview',digest,counts:{exercises:bases.exercises.size,equipment:bases.equipment.size,templates:bases.templates.size},paths:documents.map(d=>d.path),note:'Insert absent documents only; existing records and revisions are never overwritten. Production apply needs separate approval.'},null,2));return;
 }
 const hash=args.find(a=>a.startsWith('--digest='))?.slice(9);
 const project=args.find(a=>a.startsWith('--project='))?.slice(10);
 if(hash!==digest || !project)throw Error('matching_preview_digest_and_project_required');
 const emulator=process.env.FIRESTORE_EMULATOR_HOST;
 if(emulator && (!/^127\.0\.0\.1:\d+$/.test(emulator)||!project.startsWith('demo-')))throw Error('invalid_emulator_target');
 if(!emulator && !args.includes('--approved-production-import'))throw Error('separate_production_approval_required');
 const {initializeApp,applicationDefault}=require('firebase-admin/app');
 const {getFirestore}=require('firebase-admin/firestore');
 initializeApp(emulator?{projectId:project}:{projectId:project,credential:applicationDefault()});
 const db=getFirestore();let inserted=0,skipped=0;
 for(const d of documents){
  const done=await db.runTransaction(async tx=>{const ref=db.doc(d.path),snap=await tx.get(ref);if(snap.exists)return false;tx.create(ref,d.value);return true;});
  done?inserted++:skipped++;
 }
 console.log(JSON.stringify({mode:'apply',project,digest,inserted,skipped}));
}
main().catch(()=>{console.error('Training import stopped. Check the preview digest, target and authorization; no existing records are overwritten.');process.exitCode=1;});
