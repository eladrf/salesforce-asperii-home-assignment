/**
 * Backend for the dogBreedManager LWC.
 *
 * A breed counts as "in the org" when a Dog_Breed__c record has the same Dog API id, or the
 * same name when the record was added by hand and has no API id. All queries and DML run in
 * user mode, so the running user's object and field permissions are respected.
 */
public with sharing class DogBreedController {
    @AuraEnabled
    public static DogBreedPage getBreedPage(Integer pageNumber) {
        try {
            DogBreedPage page = DogApiService.getBreeds(pageNumber);

            System.debug('DogBreedController.getBreedPage: page ' + page);

            applyRecordIds(page.breeds);//add to each breed the recordId of the matching Dog_Breed__c record, if any
            return page;
        } catch (Exception e) {
            throw toAuraException(e);
        }
    }

    /**
     * Returns the matching record id per API id. Called after every create or delete so the
     * table reflects the org without calling the external API again.
     */
    @AuraEnabled
    public static Map<String, Id> getExistingRecordIds(List<DogBreed> breeds) {
        try {
            return findExistingRecordIds(breeds);
        } catch (Exception e) {
            throw toAuraException(e);
        }
    }

    @AuraEnabled
    public static Integer createBreeds(List<DogBreed> breeds) {
        if (breeds == null || breeds.isEmpty()) {
            return 0;
        }
        try {
            List<Dog_Breed__c> records = new List<Dog_Breed__c>();
            for (DogBreed breed : breeds) {
                records.add(breed.toRecord());
            }
            // Upsert on the API id so a double click or a stale table never creates duplicates
            Database.upsert(records, Dog_Breed__c.Dog_API_Id__c, true, AccessLevel.USER_MODE);
            return records.size();
        } catch (Exception e) {
            throw toAuraException(e);
        }
    }

    @AuraEnabled
    public static Integer deleteBreeds(List<Id> recordIds) {
        if (recordIds == null || recordIds.isEmpty()) {
            return 0;
        }
        try {
            List<Dog_Breed__c> records = new List<Dog_Breed__c>();
            for (Id recordId : new Set<Id>(recordIds)) {
                records.add(new Dog_Breed__c(Id = recordId));
            }
            Database.delete(records, true, AccessLevel.USER_MODE);
            return records.size();
        } catch (Exception e) {
            throw toAuraException(e);
        }
    }

    private static void applyRecordIds(List<DogBreed> breeds) {
        Map<String, Id> existing = findExistingRecordIds(breeds);
        for (DogBreed breed : breeds) {
            breed.recordId = existing.get(breed.apiId);
        }
    }

    private static Map<String, Id> findExistingRecordIds(List<DogBreed> breeds) {
        Map<String, Id> result = new Map<String, Id>();
        if (breeds == null || breeds.isEmpty()) {
            return result;
        }

        Set<String> apiIds = new Set<String>();
        Set<String> names = new Set<String>();
        for (DogBreed breed : breeds) {
            if (String.isNotBlank(breed.apiId)) {
                apiIds.add(breed.apiId);
            }
            if (String.isNotBlank(breed.name)) {
                names.add(breed.name);
            }
        }

        Map<String, Id> idByApiId = new Map<String, Id>();
        Map<String, Id> idByName = new Map<String, Id>();
        for (Dog_Breed__c record : [
            SELECT Id, Name, Dog_API_Id__c
            FROM Dog_Breed__c
            WHERE Dog_API_Id__c IN :apiIds OR Name IN :names
            WITH USER_MODE
        ]) {
            if (record.Dog_API_Id__c != null) {
                idByApiId.put(record.Dog_API_Id__c.toLowerCase(), record.Id);
            }
            idByName.put(record.Name.toLowerCase(), record.Id);
        }

        for (DogBreed breed : breeds) {
            Id recordId = breed.apiId == null ? null : idByApiId.get(breed.apiId.toLowerCase());
            if (recordId == null && breed.name != null) {
                recordId = idByName.get(breed.name.toLowerCase());
            }
            if (recordId != null) {
                result.put(breed.apiId, recordId);
            }
        }
        return result;
    }

    private static AuraHandledException toAuraException(Exception e) {
        String message = e instanceof DmlException ? ((DmlException) e).getDmlMessage(0) : e.getMessage();
        AuraHandledException auraException = new AuraHandledException(message);
        auraException.setMessage(message);
        return auraException;
    }
}