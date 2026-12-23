/**
 * Pravadh DocSign - publishes DocSign_Envelope_Event__e. Subscribe from Flow
 * (e.g. a Pause element resuming when Status = Completed) or from Apex.
 * Internal event types consumed by DocSignEventHandler: RoutingAdvanced, AllSigned, Declined.
 */
public without sharing class DocSignEvents {
    public static void publish(List<DocSign_Envelope__c> envelopes, String eventType, Id recipientId) {
        List<DocSign_Envelope_Event__e> evs = new List<DocSign_Envelope_Event__e>();
        for (DocSign_Envelope__c e : envelopes) {
            evs.add(
                new DocSign_Envelope_Event__e(
                    Envelope_Id__c = e.Id,
                    Envelope_Key__c = e.Envelope_Key__c,
                    Document_Id__c = e.Document__c,
                    Record_Id__c = e.Record_Id__c,
                    Object_API_Name__c = e.Object_API_Name__c,
                    Status__c = e.Status__c,
                    Event_Type__c = eventType,
                    Recipient_Id__c = recipientId
                )
            );
        }
        if (evs.isEmpty()) {
            return;
        }
        List<Database.SaveResult> results = EventBus.publish(evs);
        // EventBus.publish never throws. If the bus refuses an event (for example the Site guest user
        // has no Create access to the event), run the follow-up work directly so routing never stalls.
        List<Id> failed = new List<Id>();
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                System.debug(LoggingLevel.WARN, 'DocSign event ' + eventType + ' not published: ' + results[i].getErrors());
                failed.add(Id.valueOf(evs[i].Envelope_Id__c));
            }
        }
        if (!failed.isEmpty() && DocSignEventHandler.INTERNAL_TYPES.contains(eventType)) {
            DocSignEventHandler.runAsync(new Map<String, List<Id>>{ eventType => failed });
        }
    }

    public static void publish(Id envelopeId, String eventType, Id recipientId) {
        publish([SELECT Id, Envelope_Key__c, Document__c, Record_Id__c, Object_API_Name__c, Status__c FROM DocSign_Envelope__c WHERE Id = :envelopeId WITH SYSTEM_MODE], eventType, recipientId);
    }
}
