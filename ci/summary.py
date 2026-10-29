import json,os
from pathlib import Path
root=Path('run/evidence');root.mkdir(parents=True,exist_ok=True)
status={'passed':False,'finalCreated':False,'message':'Bootstrap/container did not finish; inspect bootstrap-evidence.','jobStatus':os.environ.get('JOB_STATUS')}
if (root/'status.json').exists():status.update(json.loads((root/'status.json').read_text()))
if os.environ.get('JOB_STATUS')!='success':status['passed']=False
(root/'workflow-result.json').write_text(json.dumps(status,indent=2))
summary=Path(os.environ.get('GITHUB_STEP_SUMMARY','summary.md'))
with summary.open('a') as f:
    f.write('## WE-02.5 validation\n\n'+('PASS — verified FINAL is in the final artifact.' if status['passed'] else 'FAIL / NOT FINAL — no validated FINAL is delivered. Inspect the evidence artifact.')+'\n\nPhysical RTX 4050 performance and native Windows execution were not tested.\n')
