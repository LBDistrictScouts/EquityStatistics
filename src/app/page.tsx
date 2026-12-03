import GreyScaleHeader from '../components/Header/GreyScaleHeader';
import Explanation from '../components/Explaination/Explanation';
import Process from '../components/Process/Process';
import AuditLoader from '../components/Audit/AuditLoader';
import Contact from '../components/Contact/Contact';

export default function Home() {
    return (
        <>
            <GreyScaleHeader/>
            <Explanation/>
            <Process/>
            <AuditLoader/>
            <Contact/>
        </>
    );
}
