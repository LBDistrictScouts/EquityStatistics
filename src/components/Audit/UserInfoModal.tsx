import React, {useEffect, useState} from "react";
import {UserResponse, userResourceInfo, UserProfile, Term} from "./osm-data";
import {Container, Form, Modal, Button} from "react-bootstrap";
import {Section} from './osm-data';
import {setValidCookie} from "../../utilities";
import {getCookie} from "typescript-cookie";

interface UserInfoModalProps {
    buttonLabel: string

    section: Section | undefined
    term: Term | undefined

    setSection: Function
    setTerm: Function
}

/**
 * The term to select for a section: the saved one if it belongs to the section, otherwise the current one,
 * otherwise the first, which is what the form would show.
 */
function defaultTermId(section: Section | undefined): number | undefined {
    const today = new Date();
    const savedTermId = Number(getCookie('term-id'));

    const term = section?.terms.find(term => term.term_id === savedTermId)
        ?? section?.terms.find(term => today >= new Date(term.startdate) && today <= new Date(term.enddate))
        ?? section?.terms[0];

    return term?.term_id;
}


export default function UserInfoModal({buttonLabel, section, term, setTerm, setSection}: UserInfoModalProps) {
    const [showUIM, setShowUIM] = useState(false);

    const handleClose = () => setShowUIM(false);
    const handleShow = () => setShowUIM(true);

    const [sectionData, setSectionData] = useState<UserProfile>();
    const [selectedSection, setSelectedSection] = useState<Section>();
    const [selectedTermId, setSelectedTermId] = useState<number>();



    useEffect(() => {
        userResourceInfo().then((userResponse: UserResponse) => {
            const data: UserProfile|undefined = userResponse.data

            setSectionData(data);

            if (!data) {
                return
            }

            const savedSection = data.sections?.find(section => section.section_id === Number(getCookie('section-id')));
            if (savedSection) {
                setSection(savedSection)
            }

            // Select what the form shows, so it can be submitted without changing anything.
            const initialSection = savedSection ?? data.sections?.[0];
            setSelectedSection(initialSection);
            setSelectedTermId(defaultTermId(initialSection));
        })
    }, [setSection, setTerm]);

    const handleSectionChange = (event: React.ChangeEvent<HTMLSelectElement>) => {
        const newSection = sectionData?.sections?.find(section => section.section_id === Number(event.target.value));
        setSelectedSection(newSection);
        setSelectedTermId(defaultTermId(newSection));
    };

    const handleTermChange = (event: React.ChangeEvent<HTMLSelectElement>) => {
        setSelectedTermId(Number(event.target.value));
    };

    const handleSectionTermFormSubmit = (event: React.FormEvent) => {
        // event.preventDefault();
        setValidCookie('section-id', selectedSection?.section_id);
        setSection(selectedSection)

        const getTermData = (termId: number|undefined): Term|undefined => {
            if (!selectedSection || !termId) {
                return undefined
            }

            return selectedSection.terms.find(term => term.term_id === termId);
        };

        setValidCookie('term-id', selectedTermId)
        const selectedTerm = getTermData(selectedTermId)
        setTerm(selectedTerm)

        setShowUIM(false);
        window.location.hash = 'audit';
    };

    return (
        <>
            <Button variant={'primary'} size={'lg'} className="btn-default" onClick={handleShow}>{buttonLabel}</Button>
            <Modal size={'lg'} show={showUIM} scrollable={true} onHide={handleClose} dialogClassName={'dark'} backdrop="static" keyboard={false}>
                <Form onSubmit={handleSectionTermFormSubmit}>
                    <Modal.Header closeButton>
                        <Modal.Title>Modal title</Modal.Title>
                    </Modal.Header>
                    <Modal.Body>
                        <Container className="p-3" fluid>
                            <Form.Label htmlFor="sectionSelect">Select OSM Section</Form.Label>
                            <Form.Select id="sectionSelect" value={selectedSection?.section_id} onChange={handleSectionChange}>
                                {sectionData?.sections.map(section => (
                                    <option key={section.section_id} value={section.section_id}>
                                        {section.group_name}: {section.section_name} ({section.section_type})
                                    </option>
                                ))}
                            </Form.Select>
                            <Form.Label htmlFor="termSelect" className="pt-3">Select OSM Section Term</Form.Label>
                            <Form.Select id="termSelect" value={selectedTermId} disabled={!selectedSection} onChange={handleTermChange}>
                                {selectedSection?.terms.map(term => (
                                    <option key={term.term_id} value={term.term_id}>
                                        {term.name} ({term.startdate} - {term.enddate})
                                    </option>
                                ))}
                            </Form.Select>
                        </Container>
                    </Modal.Body>
                    <Modal.Footer>
                        <Button variant="secondary" onClick={handleClose}>Close</Button>
                        <Button variant="primary" type="submit" onSubmit={handleSectionTermFormSubmit}>Submit</Button>
                    </Modal.Footer>
                </Form>
            </Modal>
        </>
    );

}
