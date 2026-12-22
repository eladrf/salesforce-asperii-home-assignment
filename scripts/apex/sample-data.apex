// Sample data for the adoption demo.
// Run with: sf apex run --file scripts/apex/sample-data.apex
//
// Breeds are loaded from the Dog API through the same classes the Breed Catalog page uses,
// then 8 available shelter dogs are created. Safe to run more than once: breeds are upserted
// on their API id and dogs are only created when the shelter has none yet.

Set<String> wantedBreeds = new Set<String>{
    'Affenpinscher',        // hypoallergenic, small
    'Bichon Frise',         // hypoallergenic, small
    'Irish Water Spaniel',  // hypoallergenic, only the male is over 25 kg
    'Akita',                // male and female over 25 kg
    'Alaskan Malamute',     // male and female over 25 kg
    'Basset Hound'          // only the male is over 25 kg
};

List<DogBreed> breedsToSave = new List<DogBreed>();
Integer pageNumber = 1;
Boolean hasNext = true;
while (hasNext && breedsToSave.size() < wantedBreeds.size() && pageNumber <= 10) {
    DogBreedPage page = DogApiService.getBreeds(pageNumber);
    for (DogBreed breed : page.breeds) {
        if (wantedBreeds.contains(breed.name)) {
            breedsToSave.add(breed);
        }
    }
    hasNext = page.hasNext;
    pageNumber++;
}
DogBreedController.createBreeds(breedsToSave);

Map<String, Id> breedIds = new Map<String, Id>();
for (Dog_Breed__c breed : [SELECT Id, Name FROM Dog_Breed__c WHERE Name IN :wantedBreeds]) {
    breedIds.put(breed.Name, breed.Id);
}

if ([SELECT COUNT() FROM Shelter_Dog__c] == 0) {
    insert new List<Shelter_Dog__c>{
        new Shelter_Dog__c(Name = 'Rex', Breed__c = breedIds.get('Akita'), Age__c = 3, Sex__c = 'Male'),
        new Shelter_Dog__c(Name = 'Luna', Breed__c = breedIds.get('Akita'), Age__c = 2, Sex__c = 'Female'),
        new Shelter_Dog__c(Name = 'Bear', Breed__c = breedIds.get('Alaskan Malamute'), Age__c = 5, Sex__c = 'Male'),
        new Shelter_Dog__c(Name = 'Max', Breed__c = breedIds.get('Basset Hound'), Age__c = 4, Sex__c = 'Male'),
        new Shelter_Dog__c(Name = 'Daisy', Breed__c = breedIds.get('Basset Hound'), Age__c = 1.5, Sex__c = 'Female'),
        new Shelter_Dog__c(Name = 'Charlie', Breed__c = breedIds.get('Irish Water Spaniel'), Age__c = 6, Sex__c = 'Male'),
        new Shelter_Dog__c(Name = 'Bella', Breed__c = breedIds.get('Bichon Frise'), Age__c = 2, Sex__c = 'Female'),
        new Shelter_Dog__c(Name = 'Milo', Breed__c = breedIds.get('Affenpinscher'), Age__c = 0.5, Sex__c = 'Male')
    };
}
