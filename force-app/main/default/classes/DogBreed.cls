/**
 * A single breed as returned by the Dog API, already mapped to the shape of Dog_Breed__c.
 * Used both as the response to the LWC and as the input when the user creates records.
 */
public with sharing class DogBreed {
    @AuraEnabled
    public String apiId { get; set; }
    @AuraEnabled
    public String name { get; set; }
    @AuraEnabled
    public String description { get; set; }
    @AuraEnabled
    public Decimal averageLifespan { get; set; }
    @AuraEnabled
    public Decimal maleAverageWeight { get; set; }
    @AuraEnabled
    public Decimal femaleAverageWeight { get; set; }
    @AuraEnabled
    public Boolean hypoallergenic { get; set; }

    // Id of the matching Dog_Breed__c record, null when the breed is not in the org yet
    @AuraEnabled
    public Id recordId { get; set; }

    public Dog_Breed__c toRecord() {
        return new Dog_Breed__c(
            Name = name,
            Dog_API_Id__c = apiId,
            Description__c = description,
            Average_Lifespan__c = averageLifespan,
            Male_Average_Weight__c = maleAverageWeight,
            Female_Average_Weight__c = femaleAverageWeight,
            Hypoallergenic__c = hypoallergenic == true
        );
    }
}