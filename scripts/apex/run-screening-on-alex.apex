// Quick smoke test: invoke the screener directly on Alex
List<Account> alex = [SELECT Id, Name FROM Account WHERE FirstName='Alex' AND LastName='Martinez' AND IsPersonAccount=true LIMIT 1];
if (alex.isEmpty()) { System.debug('Alex not found'); return; }

StudyEligibilityScreener.ScreenRequest req = new StudyEligibilityScreener.ScreenRequest();
req.patientId = alex[0].Id;
List<StudyEligibilityScreener.ScreenResponse> resps = StudyEligibilityScreener.screen(new List<StudyEligibilityScreener.ScreenRequest>{ req });

System.debug('=== Success: ' + resps[0].isSuccess);
System.debug('=== Patient: ' + resps[0].patientName);
if (resps[0].errorMessage != null) System.debug('=== Error: ' + resps[0].errorMessage);
System.debug('=== SUMMARY START ===');
System.debug(resps[0].summaryMarkdown);
System.debug('=== SUMMARY END ===');
