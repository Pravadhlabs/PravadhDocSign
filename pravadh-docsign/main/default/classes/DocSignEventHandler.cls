/**
 * Pravadh DocSign - consumes internal envelope events and runs follow-up work asynchronously
 * as the platform event process user (never as the Site guest user).
 */
public without sharing class DocSignEventHandler {
    public static final Set<String> INTERNAL_TYPES = new Set<String>{ 'RoutingAdvanced', 'AllSigned', 'Declined' };

    public static void handle(List<DocSign_Envelope_Event__e> events) {
        Map<String, List<Id>> work = new Map<String, List<Id>>();
        for (DocSign_Envelope_Event__e ev : events) {
            if (INTERNAL_TYPES.contains(ev.Event_Type__c) && String.isNotBlank(ev.Envelope_Id__c)) {
                if (!work.containsKey(ev.Event_Type__c)) {
                    work.put(ev.Event_Type__c, new List<Id>());
                }
                work.get(ev.Event_Type__c).add(Id.valueOf(ev.Envelope_Id__c));
            }
        }
        runAsync(work);
    }

    /** Queues the follow-up job (next-signer emails, decline notices, finalization). */
    public static void runAsync(Map<String, List<Id>> work) {
        if (work == null || work.isEmpty()) {
            return;
        }
        if (Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
            System.enqueueJob(new DocSignEventJob(work));
        } else {
            System.debug(LoggingLevel.ERROR, 'DocSign: queueable limit reached, follow-up work not queued: ' + work);
        }
    }
}
