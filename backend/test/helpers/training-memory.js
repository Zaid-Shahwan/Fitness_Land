const {randomUUID}=require('node:crypto');
module.exports=function memory(){
 const records=new Map();let queue=Promise.resolve();
 const snap=path=>({id:path.split('/').at(-1),exists:records.has(path),data:()=>structuredClone(records.get(path))});
 const doc=path=>({path,id:path.split('/').at(-1),get:async()=>snap(path),collection:n=>collection(path+'/'+n),set:async v=>records.set(path,structuredClone(v)),update:async v=>records.set(path,{...records.get(path),...structuredClone(v)}),delete:async()=>records.delete(path)});
 function collection(path,filters=[],order=null,limit=Infinity,cursor=null){
  const get=async()=>{let values=[...records].filter(([k,v])=>k.startsWith(path+'/')&&k.split('/').length===path.split('/').length+1&&filters.every(([field,op,want])=>{const x=v[field];return op==='=='?x===want:op==='>'?x>want:op==='<='?x<=want:op==='!='?x!=null&&x!==want:false;}));
   values.sort(([a,x],[b,y])=>{const field=typeof order?.[0]==='string'?order[0]:null;const p=field?x[field]:a,q=field?y[field]:b;return (p<q?-1:p>q?1:0)*(order?.[1]==='desc'?-1:1);});
   if(cursor)values=values.filter(([k])=>k.split('/').at(-1)>(typeof cursor==='string'?cursor:cursor.id));return {docs:values.slice(0,limit).map(([k])=>snap(k))};};
  return {doc:(id=randomUUID())=>doc(path+'/'+id),where:(...f)=>collection(path,[...filters,f],order,limit,cursor),orderBy:(...o)=>collection(path,filters,o,limit,cursor),limit:n=>collection(path,filters,order,n,cursor),startAfter:c=>collection(path,filters,order,limit,c),get,count:()=>({get:async()=>({data:()=>({count:[...records].filter(([k,v])=>k.startsWith(path+'/')&&k.split('/').length===path.split('/').length+1&&filters.every(([f,o,w])=>o==='=='?v[f]===w:o==='>'?v[f]>w:o==='<='?v[f]<=w:false)).length})})})};
 }
 const db={collection,getAll:async(...refs)=>Promise.all(refs.map(r=>r.get())),runTransaction(fn){const job=queue.then(async()=>{const writes=[];const value=await fn({get:r=>r.get(),set:(r,v)=>writes.push(()=>records.set(r.path,structuredClone(v))),update:(r,v)=>writes.push(()=>records.set(r.path,{...records.get(r.path),...structuredClone(v)})),create:(r,v)=>{if(records.has(r.path))throw Error('exists');writes.push(()=>records.set(r.path,structuredClone(v)));},delete:r=>writes.push(()=>records.delete(r.path))});writes.forEach(f=>f());return value;});queue=job.catch(()=>{});return job;}};
 return {db,records};
};
