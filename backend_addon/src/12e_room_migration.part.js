// Explicit, owner-only backfill. Idempotent, bounded, and safe against concurrent room writes.
if(p==="/api/maintenance/rooms"&&req.method==="POST"){
  if(A.r!=="owner")return bad("للمالك فقط",403);
  const after=String(body.after||"");
  if(after&&!/^[a-zA-Z0-9_-]{1,160}$/.test(after))return bad("مؤشر غير صالح");
  const token=await getToken(env);
  const root="projects/"+token.project+"/databases/(default)/documents/srm/";
  const response=await F(env,"POST",":runQuery",{structuredQuery:{
    from:[{collectionId:"srm"}],limit:101,
    orderBy:[{field:{fieldPath:"__name__"},direction:"ASCENDING"}],
    ...(after?{startAt:{values:[{referenceValue:root+after}],before:false}}:{})
  }});
  if(!response.ok)return bad("تعذر قراءة الدفعة",503);
  const docs=(await response.json()).filter(x=>x.document).map(x=>x.document);
  const writes=[];
  for(const doc of docs.slice(0,100)){
    const r=toDoc(doc);
    const index=roomIndex(r);
    if(JSON.stringify(r.participantCodes)===JSON.stringify(index.participantCodes)&&r.roomOrder===index.roomOrder&&r.availableUntil===index.availableUntil&&JSON.stringify(r.memberCodes)===JSON.stringify(index.memberCodes))continue;
    writes.push(()=>({update:{name:doc.name,fields:encF(index)},updateMask:{fieldPaths:Object.keys(index)},currentDocument:{updateTime:doc.updateTime}}));
  }
  if(body.apply===true&&writes.length&&!await tribeCommit(env,writes))return bad("تغيرت غرفة. أعد نفس الدفعة",409);
  return J({scanned:Math.min(100,docs.length),needed:writes.length,updated:body.apply===true?writes.length:0,
    next:docs.length>100?decodeURIComponent(docs[99].name.split("/").pop()):""});
}
