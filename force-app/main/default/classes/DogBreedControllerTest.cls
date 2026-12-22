@IsTest
private class DogBreedControllerTest {
    private static final String USERNAME = 'breed.manager@dogbreeds.test';

    // The controller runs in user mode, so every test runs as a user with the app's permission set
    @TestSetup
    static void createUser() {
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User manager = new User(
            Username = USERNAME + '.' + UserInfo.getOrganizationId(),
            LastName = 'Manager',
            Email = 'breed.manager@example.com',
            Alias = 'bmanager',
            ProfileId = standardProfile.Id,
            TimeZoneSidKey = 'Asia/Jerusalem',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert manager;

        PermissionSet permissionSet = [SELECT Id FROM PermissionSet WHERE Name = 'Dog_Breed_Manager' LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = manager.Id, PermissionSetId = permissionSet.Id);
    }

    private static User manager() {
        return [SELECT Id FROM User WHERE Username = :USERNAME + '.' + UserInfo.getOrganizationId()];
    }

    private static DogBreed akita() {
        DogBreed breed = new DogBreed();
        breed.apiId = DogApiMock.AKITA_ID;
        breed.name = 'Akita';
        breed.averageLifespan = 11.5;
        breed.maleAverageWeight = 52;
        breed.femaleAverageWeight = 45;
        breed.hypoallergenic = false;
        return breed;
    }

    @IsTest
    static void marksBreedsThatExistInOrg() {
        System.runAs(manager()) {
            // One breed matched by API id, one added by hand and matched by name only
            insert new List<Dog_Breed__c>{
                new Dog_Breed__c(Name = 'Affenpinscher', Dog_API_Id__c = DogApiMock.AFFENPINSCHER_ID),
                new Dog_Breed__c(Name = 'AKITA')
            };
            Test.setMock(HttpCalloutMock.class, new DogApiMock());

            Test.startTest();
            DogBreedPage page = DogBreedController.getBreedPage(1);
            Test.stopTest();

            Assert.areEqual(2, page.breeds.size());
            for (DogBreed breed : page.breeds) {
                Assert.isNotNull(breed.recordId, breed.name + ' should be marked as existing');
            }
        }
    }

    @IsTest
    static void createsBreedsWithoutDuplicates() {
        System.runAs(manager()) {
            DogBreed breed = akita();

            Test.startTest();
            Integer created = DogBreedController.createBreeds(new List<DogBreed>{ breed });
            // Creating the same breed again updates it instead of inserting a second record
            DogBreedController.createBreeds(new List<DogBreed>{ breed });
            Test.stopTest();

            Assert.areEqual(1, created);
            Dog_Breed__c record = [
                SELECT Name, Average_Lifespan__c, Male_Average_Weight__c, Hypoallergenic__c
                FROM Dog_Breed__c
            ];
            Assert.areEqual('Akita', record.Name);
            Assert.areEqual(11.5, record.Average_Lifespan__c);
            Assert.areEqual(52, record.Male_Average_Weight__c);
            Assert.isFalse(record.Hypoallergenic__c);

            Map<String, Id> existing = DogBreedController.getExistingRecordIds(new List<DogBreed>{ breed });
            Assert.areEqual(record.Id, existing.get(DogApiMock.AKITA_ID));
        }
    }

    @IsTest
    static void deletesBreeds() {
        System.runAs(manager()) {
            List<Dog_Breed__c> records = new List<Dog_Breed__c>{
                new Dog_Breed__c(Name = 'Akita'),
                new Dog_Breed__c(Name = 'Basenji')
            };
            insert records;

            Test.startTest();
            Integer deleted = DogBreedController.deleteBreeds(new List<Id>{ records[0].Id, records[1].Id });
            Test.stopTest();

            Assert.areEqual(2, deleted);
            Assert.areEqual(0, [SELECT COUNT() FROM Dog_Breed__c]);
        }
    }

    @IsTest
    static void ignoresEmptyInput() {
        System.runAs(manager()) {
            Assert.areEqual(0, DogBreedController.createBreeds(new List<DogBreed>()));
            Assert.areEqual(0, DogBreedController.deleteBreeds(null));
            Assert.isTrue(DogBreedController.getExistingRecordIds(null).isEmpty());
        }
    }

    @IsTest
    static void wrapsApiErrors() {
        System.runAs(manager()) {
            Test.setMock(HttpCalloutMock.class, new DogApiMock(503));

            Test.startTest();
            try {
                DogBreedController.getBreedPage(1);
                Assert.fail('An API error should reach the component as an AuraHandledException');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('503'));
            }
            Test.stopTest();
        }
    }

    @IsTest
    static void reportsDmlErrors() {
        System.runAs(manager()) {
            DogBreed breed = akita();
            breed.name = 'A'.repeat(90); // longer than the 80 characters the Name field allows

            try {
                DogBreedController.createBreeds(new List<DogBreed>{ breed });
                Assert.fail('Saving an invalid record should fail');
            } catch (AuraHandledException e) {
                Assert.isTrue(String.isNotBlank(e.getMessage()));
            }
        }
    }
}