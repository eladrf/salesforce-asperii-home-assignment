/**
 * One page of breeds from the Dog API together with the paging info the footer needs.
 */
public with sharing class DogBreedPage {
    
    //the line uses the DogBreed class as a template
    @AuraEnabled
    public List<DogBreed> breeds { get; set; }
    
    @AuraEnabled
    public Integer currentPage { get; set; }
    @AuraEnabled
    public Integer lastPage { get; set; }
    @AuraEnabled
    public Boolean hasPrevious { get; set; }
    @AuraEnabled
    public Boolean hasNext { get; set; }
    @AuraEnabled
    public Integer totalRecords { get; set; }

    public DogBreedPage() {
        breeds = new List<DogBreed>();
        currentPage = 1;
        lastPage = 1;
        hasPrevious = false;
        hasNext = false;
        totalRecords = 0;
    }
}